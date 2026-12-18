package home;

import jakarta.persistence.*;
import java.util.*;
import java.time.*;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.boot.*;
import org.springframework.boot.autoconfigure.*;
import org.springframework.context.annotation.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.http.*;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.socket.config.annotation.*;
import org.springframework.messaging.simp.config.MessageBrokerRegistry;
import com.nimbusds.jose.jwk.source.ImmutableSecret;

@Entity class SupportRequest {
 @Id public String id;
 public String ownerId,topic,createdAt;
 @Column(length=2000) public String message;
 public String status="Open";
 @Column(length=4000) public String reply;
}
interface Requests extends JpaRepository<SupportRequest,String>{
 List<SupportRequest> findByOwnerIdOrderByCreatedAtDesc(String ownerId);
}
@Entity class Member {
 @Id String id;
 @Column(unique=true) String email;
 String name, password, household, seat;
 @Column(unique=true) String googleSubject;
 @ElementCollection
 @CollectionTable(name="house_membership",joinColumns=@JoinColumn(name="member_id"))
 @MapKeyColumn(name="house_code") @Column(name="person_id")
 Map<String,String> seats=new HashMap<>();
 void rememberCurrent(){if(household!=null)seats.put(household,person());}
 String person(){return seat==null?id:seat;}
}
@Entity class Household {
 @Id String code;
 @Column(columnDefinition="text") String content;
 @Version long revision;
}
interface Members extends JpaRepository<Member,String>{
 @Lock(LockModeType.PESSIMISTIC_WRITE)
 @org.springframework.data.jpa.repository.Query("select m from Member m where m.id=?1")
 Optional<Member> lock(String id);
 Optional<Member> findByGoogleSubject(String googleSubject);
 Optional<Member> findByEmail(String email);
}
interface Homes extends JpaRepository<Household,String>{
 @Lock(LockModeType.PESSIMISTIC_WRITE)
 @org.springframework.data.jpa.repository.Query("select h from Household h where h.code=?1")
 Optional<Household> lock(String code);
}

@SpringBootApplication
@EnableWebSocketMessageBroker
@RestController
public class RoomSync implements WebSocketMessageBrokerConfigurer {
 public static void main(String[] args){ SpringApplication.run(RoomSync.class,args); }
 final SecretKeySpec key=new SecretKeySpec(new java.security.SecureRandom().generateSeed(32),"HmacSHA256");
 final BCryptPasswordEncoder hash=new BCryptPasswordEncoder();
 @Bean SecurityFilterChain security(HttpSecurity http) throws Exception {
 return http.csrf(c->c.disable()).sessionManagement(s->s.sessionCreationPolicy(
 org.springframework.security.config.http.SessionCreationPolicy.STATELESS))
 .authorizeHttpRequests(a->a.requestMatchers("/auth","/auth/config","/events","/error","/","/index.html","/*.js","/*.json","/*.png","/*.ico","/assets/**","/icons/**","/canvaskit/**","/*.wasm").permitAll().anyRequest().authenticated())
 .oauth2ResourceServer(o->o.jwt(j->j.decoder(NimbusJwtDecoder.withSecretKey(key).build()))).build();
 }
 public void registerStompEndpoints(StompEndpointRegistry r){r.addEndpoint("/events");}
 public void configureMessageBroker(MessageBrokerRegistry r){r.enableSimpleBroker("/topic");}
 static void check(boolean ok,String reason){ if(!ok)throw new ResponseStatusException(HttpStatus.BAD_REQUEST,reason); }
 final String client=System.getenv().getOrDefault("GOOGLE_CLIENT_ID","").trim();
 final JwtDecoder google=NimbusJwtDecoder.withJwkSetUri("https://www.googleapis.com/oauth2/v3/certs").build();
 @GetMapping("/auth/config")
 Map<String,String> config(){return Map.of("googleClientId",client);}
 Map<String,String> googleLogin(String raw){
  check(!client.isBlank(),"Google sign-in is not configured");
  Jwt token;
  try{token=google.decode(raw);}catch(JwtException failure){throw new ResponseStatusException(HttpStatus.UNAUTHORIZED,"Invalid Google token");}
  check(Set.of("accounts.google.com","https://accounts.google.com").contains(token.getClaimAsString("iss"))
    && token.getAudience()!=null && token.getAudience().contains(client)
    && token.getExpiresAt()!=null && token.getExpiresAt().isAfter(Instant.now())
    && token.getSubject()!=null && Boolean.TRUE.equals(token.getClaimAsBoolean("email_verified")),"Invalid Google identity");
  String email=token.getClaimAsString("email").toLowerCase(Locale.ROOT);
  Member m=members.findByGoogleSubject(token.getSubject()).orElse(null);
  if(m==null){
   check(members.findByEmail(email).isEmpty(),"An account already exists. Use your email password.");
   m=new Member();m.id=UUID.randomUUID().toString();m.email=email;m.googleSubject=token.getSubject();
   String name=Objects.toString(token.getClaimAsString("name"),email.split("@")[0]);
   m.name=name.substring(0,Math.min(32,name.length()));members.save(m);
  }
  return session(m);
 }
 @org.springframework.beans.factory.annotation.Autowired Requests requests;
 @GetMapping("/support")
 List<SupportRequest> tickets(java.security.Principal user){return requests.findByOwnerIdOrderByCreatedAtDesc(user.getName());}
 @PostMapping("/support")
 SupportRequest submit(java.security.Principal user,@RequestBody Map<String,String> input){
  var t=new SupportRequest();t.id=UUID.randomUUID().toString();t.ownerId=user.getName();
  t.createdAt=Instant.now().toString();t.topic=input.getOrDefault("topic","");t.message=input.getOrDefault("message","").trim();
  check(t.topic.length()<=60&&!t.message.isEmpty()&&t.message.length()<=2000,"Describe your issue in 1–2000 characters");
  return requests.save(t);
 }
 @PostMapping("/auth")
 Map<String,String> auth(@RequestBody Map<String,String> body){
 if(body.containsKey("googleToken"))return googleLogin(body.get("googleToken"));
 return authenticate(body);
 }
 @org.springframework.beans.factory.annotation.Autowired Members members;
 Map<String,String> authenticate(Map<String,String> body){
 String email=body.getOrDefault("email","").trim().toLowerCase(Locale.ROOT);
 String password=body.getOrDefault("password","");
 check(email.matches(".+@.+[.].+")&&email.length()<200&&password.length()>=8&&password.getBytes(java.nio.charset.StandardCharsets.UTF_8).length<=72,"Enter an email and a password of 8–72 bytes");
 Member m=members.findByEmail(email).orElse(null);
 if(body.containsKey("name")){
 String name=body.get("name").trim();
 check(m==null&&!name.isBlank()&&name.length()<=32,"Email taken or invalid name");
 m=new Member(); m.id=UUID.randomUUID().toString();m.email=email;m.password=hash.encode(password);m.name=name;members.save(m);
 }else check(m!=null&&m.password!=null&&hash.matches(password,m.password),"Invalid credentials");
 return session(m);
 }
 Map<String,String> session(Member m){
 var claims=JwtClaimsSet.builder().subject(m.id).expiresAt(Instant.now().plus(Duration.ofDays(7))).build();
 var jwt=new NimbusJwtEncoder(new ImmutableSecret<>(key)).encode(JwtEncoderParameters.from(JwsHeader.with(MacAlgorithm.HS256).build(),claims));
 return Map.of("token",jwt.getTokenValue());
 }
}
