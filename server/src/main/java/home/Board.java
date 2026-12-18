package home;

import com.fasterxml.jackson.databind.*;
import com.fasterxml.jackson.databind.node.*;
import java.security.Principal;
import java.time.*;
import java.util.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.transaction.support.*;
import org.springframework.beans.factory.annotation.Autowired;
import static home.RoomSync.check;

@RestController
class Board {
 @Autowired Members members;
 @Autowired Homes homes;
 @Autowired ObjectMapper json;
 @Autowired SimpMessagingTemplate events;
 record Entry(String id,String title,String payer,long amount,Map<String,Long> shares,String date,String method,String kind,String receipt){}
 record Settlement(String id,String from,String to,long amount,boolean confirmed){}
 record Item(String id,String title,String category,String status,String owner,Integer remaining,Map<String,Integer> claims,String room){
  Item {
   if(room==null)room=category==null?"Other":category;
   if(claims==null)claims=owner.isEmpty()?Map.of():Map.of(owner,remaining==null?1:remaining);
  }
 }
 record Chore(String id,String title,String owner,String due,int days){}
 record Bill(String id,String title,String due,long amount,String kind,int anchor){}
 static class State {
  public List<String> rooms=new ArrayList<>();
  public Map<String,String> invites=new LinkedHashMap<>();
  public List<Bill> bills=new ArrayList<>();
  public String title,channel=UUID.randomUUID().toString();
  public int version;
  public Map<String,String> people=new LinkedHashMap<>();
  public List<Entry> expenses=new ArrayList<>();
  public Map<String,String> photos=new HashMap<>();
  public List<Item> items=new ArrayList<>();
  public List<Settlement> payments=new ArrayList<>();
  public List<Chore> chores=new ArrayList<>();
  public List<String> history=new ArrayList<>();
 }
 static String uid(){return UUID.randomUUID().toString();}
 static String field(JsonNode b,String key){
  String s=b.path(key).asText("").trim();
  check(!s.isEmpty()&&s.length()<=80,"Enter "+key+" (max 80 characters)");return s;
 }
 static long money(JsonNode n){
  check(n.isIntegralNumber()&&n.canConvertToLong()&&n.asLong()>0&&n.asLong()<=1000000000,"Invalid amount");return n.asLong();
 }
 static String day(JsonNode b){
  try{return LocalDate.parse(field(b,"date")).toString();}
  catch(Exception e){throw new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.BAD_REQUEST,"Invalid date");}
 }
 static Map<String,Long> split(JsonNode b,long total,Set<String> people){
  var shares=new LinkedHashMap<String,Long>();
  b.path("shares").fields().forEachRemaining(e->{
   check(people.contains(e.getKey()),"Unknown member");
   shares.put(e.getKey(),money(e.getValue()));
  });
  check(shares.values().stream().mapToLong(Long::longValue).sum()==total,"Shares must add up to the total");
  return shares;
 }
 static String room(State s,JsonNode b){
  String name=field(b,b.hasNonNull("room")?"room":"category");
  if(name.equalsIgnoreCase("Other"))return "Other";
  check(name.length()<=40&&!name.equalsIgnoreCase("All")&&!name.equalsIgnoreCase("Other"),"Enter a valid room name");
  for(String existing:s.rooms)if(existing.equalsIgnoreCase(name))return existing;
  check(s.rooms.size()<100,"Room limit reached");
  s.rooms.add(name);
  return name;
 }
 static Integer count(JsonNode b,String status){
  if(status.equals("In stock")||!b.hasNonNull("remaining"))return null;
  var n=b.get("remaining");
  check(n.isIntegralNumber()&&n.asLong()>0&&n.asLong()<=9999,"Enter a quantity between 1 and 9999");return n.asInt();
 }
 static void apply(State s,String me,JsonNode b){
  String action=field(b,"action"),id=b.path("id").asText(), label=action;
  switch(action){
   case "guest","rename","cancelGuest" -> {
    check(s.people.keySet().iterator().next().equals(me),"Only the household creator can do this");
    if(action.equals("guest")){
     String name=field(b,"title");
     check(s.people.values().stream().noneMatch(n->n.equalsIgnoreCase(name)),"Name already in use");
     String guest=uid();s.people.put(guest,name);s.invites.put(guest,uid().replace("-","").substring(0,20));
     label="added "+name+" as a guest";
    }else if(action.equals("rename")){
     s.title=field(b,"title");label="renamed the household to "+s.title;
    }else{
     check(s.invites.containsKey(id)&&s.expenses.stream().noneMatch(x->x.shares.containsKey(id))&&s.chores.stream().noneMatch(x->x.owner.equals(id))&&s.payments.stream().noneMatch(x->x.to.equals(id)),"Only unused guest spots can be removed");
     label="removed guest "+s.people.remove(id);s.invites.remove(id);
    }
   }
   case "bill" -> {
    String due=day(b);String title=field(b,"title");
    s.bills.add(new Bill(uid(),title,due,money(b.path("amount")),field(b,"kind"),LocalDate.parse(due).getDayOfMonth()));
    label="scheduled "+title;
   }
   case "paidBill","stopBill" -> {
    Bill bill=s.bills.stream().filter(x->x.id.equals(id)).findFirst().orElseThrow();
    if(action.equals("paidBill")){
     expense(s,me,b,bill.title,bill.kind);
     YearMonth next=YearMonth.from(LocalDate.parse(bill.due)).plusMonths(1);
     s.bills.set(s.bills.indexOf(bill),new Bill(id,bill.title,next.atDay(Math.min(next.lengthOfMonth(),bill.anchor)).toString(),b.path("amount").asLong(),bill.kind,bill.anchor));
     label="paid "+bill.title;
    }else{
     check(s.people.keySet().iterator().next().equals(me),"Creator only");
     s.bills.remove(bill);label="stopped reminders for "+bill.title;
    }
   }
   case "decline" -> {
    check(s.payments.removeIf(p->p.id.equals(id)&&!p.confirmed&&(p.from.equals(me)||p.to.equals(me))),"Only pending payments");
    label="cancelled a pending repayment";
   }
   case "profile" -> {
    String name=field(b,"title"),photo=b.path("photo").asText("");
    check(name.length()<=32&&photo.length()<500000,"Use a smaller photo or shorter name");
    check(s.people.entrySet().stream().noneMatch(p->!p.getKey().equals(me)&&name.equalsIgnoreCase(p.getValue())),"Name already in use");
    s.people.put(me,name);s.photos.put(me,photo);label="updated their profile";
   }
   case "need" -> {
    String title=field(b,"title");
    check(s.items.stream().noneMatch(i->i.title.equalsIgnoreCase(title)),"Already tracked. Tap the item to update it.");
    String room=room(s,b);
    s.items.addFirst(new Item(uid(),title,room,field(b,"status"),"",count(b,field(b,"status")),Map.of(),room));label="added "+title;
   }
   case "editItem" -> {
    Item i=s.items.stream().filter(x->x.id.equals(id)).findFirst().orElseThrow();
    String title=field(b,"title");
    check(s.items.stream().noneMatch(x->!x.id.equals(id)&&x.title.equalsIgnoreCase(title)),"Item name already used");
    String room=room(s,b);
    s.items.set(s.items.indexOf(i),new Item(id,title,room,i.status,i.owner,i.remaining,i.claims,room));
    label="edited "+title;
   }
   case "stock","claim","release","buy" -> {
    Item i=s.items.stream().filter(x->x.id.equals(id)).findFirst().orElseThrow();
    var claims=new LinkedHashMap<>(i.claims);
    Integer left=i.remaining;
    String status=i.status;
    switch(action){
     case "claim" -> {
      int available=(left==null?1:left)-claims.values().stream().mapToInt(Integer::intValue).sum();
      check(!status.equals("In stock")&&!claims.containsKey(me)&&available>0,"Unavailable");
      JsonNode value=b.path("quantity");
      check(value.isMissingNode()||(value.isIntegralNumber()&&value.canConvertToInt()),"Invalid quantity");
      int amount=value.asInt(0);
      if(amount==0)amount=available;
      check(amount>0&&amount<=available,"Check available quantity");
      claims.put(me,amount);
      label="claimed "+amount+" × "+i.title;
     }
     case "stock" -> {
      check(claims.isEmpty(),"Release claims before editing stock");
      status=field(b,"status");left=count(b,status);label=i.title+" · "+status;
     }
     case "release" -> {
      check(claims.remove(me)!=null,"No claim to release");label="released "+i.title;
     }
     case "buy" -> {
      Integer reserved=claims.remove(me);
      check(reserved!=null,"Claim first");
      int bought=1;
      if(left!=null){
       Integer n=count(b,"Out");
       check(n!=null&&n<=reserved,"Check the purchased quantity");
       bought=n;left-=bought;
       if(left==0)left=null;
      }
      status=left==null?"In stock":"Low";
      expense(s,me,b,i.title,"Shopping");
      label="bought "+bought+" × "+i.title;
     }
    }
    String owner=claims.isEmpty()?"":claims.keySet().iterator().next();
    s.items.set(s.items.indexOf(i),new Item(i.id,i.title,i.category,status,owner,left,claims,i.room));
   }
   case "expense" -> {String title=field(b,"title");expense(s,me,b,title,field(b,"kind"));label="added "+title;}
   case "pay" -> {
    check(s.people.containsKey(id)&&!me.equals(id),"Invalid recipient");
    s.payments.addFirst(new Settlement(uid(),me,id,money(b.path("amount")),false));label="reported a repayment";
   }
   case "confirm" -> {
    var p=s.payments.stream().filter(x->x.id.equals(id)).findFirst().orElseThrow();
    check(!p.confirmed&&p.to.equals(me),"Recipient only");
    s.payments.set(s.payments.indexOf(p),new Settlement(id,p.from,p.to,p.amount,true));label="confirmed a payment";
   }
   case "task" -> {
    int days=b.path("days").asInt();check(days>=1&&days<=365&&s.people.containsKey(id),"Choose owner and interval");
    s.chores.addFirst(new Chore(uid(),field(b,"title"),id,day(b),days));label="scheduled "+field(b,"title");
   }
   case "done" -> {
    var c=s.chores.stream().filter(x->x.id.equals(id)).findFirst().orElseThrow();
    check(c.owner.equals(me)||(s.invites.containsKey(c.owner)&&s.people.keySet().iterator().next().equals(me)),"Assigned roommate only");
    var people=new ArrayList<>(s.people.keySet());
    String next=people.get((people.indexOf(c.owner)+1)%people.size());
    s.chores.set(s.chores.indexOf(c),new Chore(id,c.title,next,LocalDate.parse(c.due).plusDays(c.days).toString(),c.days));
    label="completed "+c.title;
   }
   default -> check(false,"Unknown action");
  }
  s.history.addFirst(s.people.get(me)+" · "+label);
 }
 static void expense(State s,String me,JsonNode b,String title,String kind){
  long amount=money(b.path("amount"));
  String receipt=b.path("receipt").asText("");
  check(receipt.length()<2000000,"Use a smaller receipt");
  s.expenses.addFirst(new Entry(uid(),title,me,amount,split(b,amount,s.people.keySet()),day(b),field(b,"method"),kind,receipt));
 }
 @Transactional(readOnly=true)
 @GetMapping("/board")
 Map<String,Object> read(Principal user)throws Exception{
  Member m=members.findById(user.getName()).orElseThrow();
  if(m.household==null)return Map.of("me",m.id,"name",m.name);
  return response(m,json.readValue(homes.findById(m.household).orElseThrow().content,State.class));
 }
 Map<String,Object> response(Member m,State s)throws Exception{
  var choices=new ArrayList<Map<String,Object>>();
  var codes=new TreeSet<>(m.seats.keySet());
  codes.add(m.household);
  for(String code:codes){
   State house=code.equals(m.household)?s:json.readValue(homes.findById(code).orElseThrow().content,State.class);
   choices.add(Map.of("code",code,"title",house.title,"count",house.people.size()));
  }
  if(!s.people.keySet().iterator().next().equals(m.person()))s.invites.replaceAll((k,v)->"");
  s.expenses.replaceAll(e->e.payer.equals(m.person())||e.shares.containsKey(m.person())?e:
    new Entry(e.id,e.title,e.payer,e.amount,e.shares,e.date,e.method,e.kind,""));
  return Map.of("houses",choices,"email",m.email,"me",m.person(),"name",m.name,"code",m.household,"board",s);}
 void saveHouse(Household h,State s)throws Exception{
  s.version++;h.content=json.writeValueAsString(s);homes.save(h);
  TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization(){
   public void afterCommit(){events.convertAndSend("/topic/"+s.channel,s.version);}
  });
 }
 @Transactional(rollbackFor=Exception.class)
 @PostMapping("/board")
 Map<String,Object> update(Principal user,@RequestBody JsonNode b)throws Exception{
  Member m=members.lock(user.getName()).orElseThrow();
  Household h;State s;
  String action=field(b,"action");
  m.rememberCurrent();
  if(action.equals("switch")){
   String code=field(b,"code");
   check(m.seats.containsKey(code),"Join this household first");
   m.household=code;m.seat=m.seats.get(code);
   return response(m,json.readValue(homes.findById(code).orElseThrow().content,State.class));
  }
  if(action.equals("create")||action.equals("join")){
   String photo=m.household==null?"":json.readValue(homes.findById(m.household).orElseThrow().content,State.class).photos.getOrDefault(m.person(),"");
   m.seat=null;
   if(action.equals("create")){
    h=new Household();h.code=uid().substring(0,12);s=new State();s.title=field(b,"title");
   }else{
    check(field(b,"action").equals("join"),"Use an invitation");
    String[] parts=field(b,"code").toLowerCase(Locale.ROOT).split(":",-1);
    check(parts.length<=2,"Invalid invite");
    check(!m.seats.containsKey(parts[0]),"Already joined. Switch to this house instead.");
    h=homes.lock(parts[0]).orElseThrow(()->new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.BAD_REQUEST,"Invalid invite"));
    s=json.readValue(h.content,State.class);
    if(parts.length==2){
     m.seat=s.invites.entrySet().stream().filter(e->e.getValue().equals(parts[1])).map(Map.Entry::getKey).findFirst().orElse(null);
     check(m.seat!=null,"Personal invite invalid or already used");
     s.invites.remove(m.seat);
    }else check(s.people.values().stream().noneMatch(n->n.equalsIgnoreCase(m.name)),"Name already listed. Ask for your personal guest code.");
   }
   m.household=h.code;m.rememberCurrent();s.photos.put(m.person(),photo);s.people.put(m.person(),m.name);s.history.addFirst(m.name+" joined");
  }else{
   check(m.household!=null,"Create or join a household first");
   check((m.seats.size()==1&&!b.has("activeHouse"))||m.household.equals(b.path("activeHouse").asText()),"Active household changed. Refresh first.");
   Map<String,Household> locked=new TreeMap<>();
   if(action.equals("profile")){
    for(String code:new TreeSet<>(m.seats.keySet()))locked.put(code,homes.lock(code).orElseThrow());
   }
   h=action.equals("profile")?locked.get(m.household):homes.lock(m.household).orElseThrow();
   s=json.readValue(h.content,State.class);
   check(s.version==b.path("version").asInt(-1),"Household changed. Refresh and try again.");
   apply(s,m.person(),b);
   if(action.equals("profile")){
    m.name=s.people.get(m.person());
    for(Household other:locked.values()){
     if(other.code.equals(m.household))continue;
     State shared=json.readValue(other.content,State.class);
     apply(shared,m.seats.get(other.code),b);
     saveHouse(other,shared);
    }
   }
  }
  saveHouse(h,s);
  return response(m,s);
 }
}
