import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kDebugMode;

import 'viewport_preview.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

import 'art.dart';

import 'package:google_sign_in/google_sign_in.dart';

import 'google_stub.dart' if (dart.library.js_interop) 'google_web.dart';

const palettes = {
  'Black & Emerald': [
    0xff09090b,
    0xff18181b,
    0xff10b981,
    0xffa1a1aa,
    0xfffafafa,
  ],
  'Ivory & Charcoal': [
    0xfffafaf7,
    0xffe8e8e3,
    0xffa3a3a3,
    0xff262626,
    0xff111111,
  ],
  'Graphite & Orange': [
    0xff121212,
    0xff222222,
    0xfff97316,
    0xffa3a3a3,
    0xffffffff,
  ],
  'Dark': [0xff10141e, 0xff202735, 0xff92baff, 0xffb0bbce, 0xfff6f8ff],
  'Bright': [0xffffffff, 0xfff1f5ff, 0xff2550ce, 0xff52617a, 0xff10192a],
};
final appearance = ValueNotifier(palettes.keys.first);
Color tone(int i) => Color(palettes[appearance.value]![i]);
Color get black => tone(0);
Color get soft => tone(1);
Color get ink => tone(4);
Color get muted => tone(3);
bool get bright => black.computeLuminance() > .5;
Color get emerald => appearance.value == 'Ivory & Charcoal' ? tone(3) : tone(2);
Color get edge => Color.lerp(soft, ink, .18)!;
const gap = SizedBox(height: 12);
const store = FlutterSecureStorage();

class TabIndex extends Notifier<int> {
  @override
  int build() => 0;
  void select(int v) => state = v;
}

final page = NotifierProvider<TabIndex, int>(TabIndex.new);
final dio = Dio(
  BaseOptions(
    baseUrl: kIsWeb
        ? Uri.base.origin
        : const String.fromEnvironment(
            'API',
            defaultValue: 'http://127.0.0.1:8096',
          ),
    connectTimeout: const Duration(seconds: 6),
  ),
);
String cash(num n) => '₹${(n / 100).toStringAsFixed(n % 100 == 0 ? 0 : 2)}';
String date(DateTime d) => d.toIso8601String().split('T')[0];
int cents(String value) {
  if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(value)) return 0;
  final p = value.split('.');
  return int.parse(p.first) * 100 +
      (p.length == 1 ? 0 : int.parse(p.last.padRight(2, '0')));
}

Map<String, int> divide(int total, List<String> ids) => {
  for (int i = 0; i < ids.length; i++)
    ids[i]: total ~/ ids.length + (i < total % ids.length ? 1 : 0),
};
void main() => runApp(const ProviderScope(child: RoomSync()));

class RoomSync extends StatelessWidget {
  const RoomSync({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: appearance,
    builder: (context, value, _) => MaterialApp(
      title: 'RoomSync',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: bright ? Brightness.light : Brightness.dark,
        colorScheme:
            ColorScheme.fromSeed(
              seedColor: emerald,
              brightness: bright ? Brightness.light : Brightness.dark,
            ).copyWith(
              primary: emerald,
              onPrimary: bright ? Colors.white : black,
              surface: black,
              onSurface: ink,
              surfaceContainerHighest: soft,
              surfaceContainerHigh: soft,
              outline: edge,
              outlineVariant: edge,
              secondary: emerald,
            ),
        scaffoldBackgroundColor: black,
        dividerColor: edge,
        appBarTheme: AppBarTheme(
          backgroundColor: black,
          surfaceTintColor: Colors.transparent,
        ),
        navigationBarTheme: NavigationBarThemeData(
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 11,
              color: states.contains(WidgetState.selected) ? emerald : muted,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: soft,
          labelStyle: TextStyle(color: muted),
          enabledBorder: OutlineInputBorder(
            borderSide: BorderSide(color: edge),
            borderRadius: BorderRadius.circular(14),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: emerald),
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            foregroundColor: ink,
            side: BorderSide(color: edge),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 52),
            textStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        ),
      ),
      builder: (context, child) {
        final app = DisplayFeatureSubScreen(child: child!);
        if (kIsWeb &&
            (kDebugMode || Uri.base.queryParameters['preview'] == '1')) {
          return ViewportPreview(child: app);
        }
        return app;
      },
      home: Shell(),
    ),
  );
}

Widget title(String t, [double size = 24, Color? color]) => Text(
  t,
  style: TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w700,
    letterSpacing: -.5,
    color: color ?? ink,
  ),
);
Widget sub(String t) =>
    Text(t, style: TextStyle(fontSize: 13, height: 1.35, color: muted));
Widget button(String t, VoidCallback? f) =>
    FilledButton(onPressed: f, child: Text(t));
Widget line(
  IconData icon,
  String label,
  String detail, {
  Widget? leading,
  Widget? end,
  VoidCallback? tap,
}) => ListTile(
  contentPadding: EdgeInsets.zero,
  onTap: tap,
  leading:
      leading ??
      CircleAvatar(
        backgroundColor: soft,
        child: Icon(icon, color: emerald, size: 21),
      ),
  title: title(label, 16),
  subtitle: sub(detail),
  trailing: end,
);

class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});
  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  final houseChanges = ValueNotifier<int>(0);
  Map data = {};
  Map get board => data['board'] ?? {};
  Map get people => board['people'] ?? {};
  String get me => data['me'] ?? '';
  List list(String k) => board[k] ?? [];
  int get tab => ref.read(page);
  int filter = 0;
  bool loading = true, busy = false;
  String token = '', channel = '';
  StompClient? socket;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    startup();
  }

  bool googleReady = false;
  StreamSubscription<GoogleSignInAuthenticationEvent>? googleEvents;
  Future<void> setupGoogle() async {
    try {
      final config = await dio.get('/auth/config');
      final client = config.data['googleClientId'] as String;
      if (client.isEmpty || !mounted) return;
      final g = GoogleSignIn.instance;
      await g.initialize(
        clientId: kIsWeb ? client : null,
        serverClientId: kIsWeb ? null : client,
      );
      if (!mounted) return;
      googleEvents = g.authenticationEvents.listen((event) async {
        if (event is GoogleSignInAuthenticationEventSignIn && me.isEmpty) {
          final token = event.user.authentication.idToken;
          if (token == null) {
            toast('Google did not return an identity token');
            return;
          }
          if (await request({'googleToken': token}, true) && mounted) {
            Navigator.of(context).popUntil((r) => r.isFirst);
          }
        }
      }, onError: (_) => toast('Google sign-in did not finish'));
      setState(() => googleReady = true);
    } catch (_) {
      if (mounted) toast('Google unavailable. Use email to continue.');
    }
  }

  Future<void> startup() async {
    try {
      masked = await store.read(key: "mask") == "true";
      final pref = await store.read(key: 'appearance');
      if (palettes.containsKey(pref)) appearance.value = pref!;
      unawaited(setupGoogle());
      token = await store.read(key: 'token') ?? '';
      if (token.isNotEmpty) await request();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void toast(String msg) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
  void logout() {
    Navigator.of(context).popUntil((r) => r.isFirst);
    search = '';
    category = 'All';
    if (googleReady) GoogleSignIn.instance.signOut();
    socket?.deactivate();
    timer?.cancel();
    channel = '';
    token = '';
    store.delete(key: 'token');
    setState(() {
      data = {};
      go(0);
    });
  }

  Future<bool> request([Map? payload, bool auth = false]) async {
    if (busy) return false;
    busy = true;
    try {
      if (auth) {
        final result = await dio.post('/auth', data: payload);
        token = result.data['token'];
        await store.write(key: 'token', value: token);
        payload = null;
      }
      final session = token;
      final response = await dio.request(
        '/board',
        data: payload == null
            ? null
            : {
                ...payload,
                'version': board['version'],
                'activeHouse': data['code'],
              },
        options: Options(
          method: payload == null ? 'GET' : 'POST',
          headers: {'Authorization': 'Bearer $token'},
        ),
      );
      if (!mounted || session != token) return false;
      final changed =
          data['code'] != null && response.data['code'] != data['code'];
      if (changed) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        search = '';
        category = 'All';
        selections.clear();
        go(0);
      }
      setState(() => data = response.data);
      houseChanges.value++;
      if (board.isNotEmpty && channel != board['channel']) {
        socket?.deactivate();
        timer?.cancel();
        channel = board['channel'];
        socket = StompClient(
          config: StompConfig(
            url: '${dio.options.baseUrl.replaceFirst('http', 'ws')}/events',
            onConnect: (frame) {
              socket?.subscribe(
                destination: '/topic/$channel',
                callback: (f) {
                  if (f.body != '${board['version']}') request();
                },
              );
            },
          ),
        )..activate();
        timer = Timer.periodic(const Duration(seconds: 45), (_) => request());
      }
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        logout();
      }
      final body = e.response?.data;
      toast(
        body is Map
            ? body['message'] ?? 'Please try again'
            : 'Could not reach RoomSync. Check the server.',
      );
      if (payload != null && !auth && board.isNotEmpty) {
        scheduleMicrotask(() => request());
      }
      return false;
    } finally {
      busy = false;
    }
  }

  @override
  void dispose() {
    houseChanges.dispose();
    googleEvents?.cancel();
    socket?.deactivate();
    timer?.cancel();
    super.dispose();
  }

  void go(int i) => setState(() {
    ref.read(page.notifier).select(i);
    filter = 0;
  });
  void openPage(
    String heading,
    Widget Function(StateSetter change, BuildContext ctx) form,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => ValueListenableBuilder(
          valueListenable: appearance,
          builder: (ctx, themeName, _) => Scaffold(
            appBar: AppBar(
              leading: const BackButton(),
              actions: [
                Icon(Icons.roofing_rounded, color: emerald),
                const SizedBox(width: 22),
              ],
            ),
            body: SafeArea(
              child: Row(
                children: [
                  if (MediaQuery.sizeOf(ctx).width >= 900)
                    Expanded(
                      flex: 4,
                      child: Container(
                        color: soft,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(40),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                title(board['title'] ?? 'RoomSync', 26),
                                gap,
                                const Flexible(child: Cottage()),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    flex: 6,
                    child: StatefulBuilder(
                      builder: (ctx, change) => ListView(
                        padding: const EdgeInsets.fromLTRB(22, 10, 22, 34),
                        children: [
                          title(heading, 28),
                          const SizedBox(height: 16),
                          form(change, ctx),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget field(
    String label,
    ValueChanged<String> update, {
    bool secret = false,
    bool numeric = false,
    String? initial,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      initialValue: initial,
      obscureText: secret,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      onChanged: update,
      decoration: InputDecoration(labelText: label),
    ),
  );
  Widget stack(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
  Widget choose(
    String value,
    List<String> values,
    ValueChanged<String> onPick, {
    Map? labels,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      items: [
        for (final v in values)
          DropdownMenuItem(value: v, child: Text(labels?[v] ?? v)),
      ],
      onChanged: (v) => onPick(v!),
    ),
  );
  Widget submit(
    BuildContext ctx,
    String label,
    Map Function() buildData, {
    bool auth = false,
  }) => button(label, () async {
    try {
      if (await request(buildData(), auth) &&
          ctx.mounted &&
          ModalRoute.of(ctx)?.isCurrent == true) {
        Navigator.pop(ctx);
      }
    } on FormatException catch (e) {
      toast(e.message);
    }
  });
  void account(bool register, {bool switching = false}) {
    String name = '', email = '', pass = '';
    openPage(
      switching
          ? 'Switch account'
          : register
          ? 'Create your account'
          : 'Welcome back',
      (change, ctx) => stack([
        if (switching) ...[
          sub('Sign in with another email. Go back for other sign-in options.'),
          gap,
        ],
        if (register) field('Your name', (v) => name = v),
        field('Email', (v) => email = v),
        field('Password · 8+ characters', (v) => pass = v, secret: true),
        submit(
          ctx,
          register ? 'Create account' : 'Sign in',
          () => {if (register) 'name': name, 'email': email, 'password': pass},
          auth: true,
        ),
      ]),
    );
  }

  void household(bool create) {
    String input = '';
    openPage(
      create ? 'Name your household' : 'Join a household',
      (change, ctx) => stack([
        field(create ? 'Household name' : 'Invitation code', (v) => input = v),
        submit(
          ctx,
          create ? 'Create household' : 'Join',
          () => {
            'action': create ? 'create' : 'join',
            if (create) 'title': input else 'code': input,
          },
        ),
      ]),
    );
  }

  Widget welcome() {
    final signed = me.isNotEmpty;
    final desktop = MediaQuery.sizeOf(context).width >= 800;
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(26, 32, 26, 26),
            child: Flex(
              direction: desktop ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: desktop
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (desktop)
                  const Expanded(
                    flex: 6,
                    child: Padding(
                      padding: EdgeInsets.all(48),
                      child: Cottage(),
                    ),
                  ),
                Flexible(
                  flex: desktop ? 5 : 0,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: desktop ? 38 : 0),
                    child: stack([
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: emerald,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              Icons.roofing_rounded,
                              color: black,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 10),
                          title('RoomSync', 22),
                        ],
                      ),
                      if (desktop)
                        const SizedBox(height: 46)
                      else
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Cottage(),
                        ),
                      stack([
                        title(
                          signed ? 'Hi, ${data['name']}' : 'Your homes.',
                          36,
                        ),
                        title(
                          signed ? 'Find your household.' : 'All in sync.',
                          36,
                          emerald,
                        ),
                        const SizedBox(height: 10),
                        sub(
                          signed
                              ? 'Start a new household or enter the code your roommate shared.'
                              : 'Share the shopping list, split bills and see whose turn it is to clean.',
                        ),
                        const SizedBox(height: 16),
                        button(
                          signed ? 'Create a household' : 'Sign in with email',
                          () => signed ? household(true) : account(false),
                        ),
                        const SizedBox(height: 12),
                        if (!signed && googleReady) ...[
                          if (kIsWeb)
                            Center(child: googleButton())
                          else
                            OutlinedButton(
                              onPressed: () async {
                                try {
                                  await GoogleSignIn.instance.authenticate();
                                } catch (_) {
                                  toast('Google sign-in cancelled');
                                }
                              },
                              child: const Text('Sign in with Google'),
                            ),
                          const SizedBox(height: 10),
                        ],
                        OutlinedButton(
                          onPressed: () =>
                              signed ? household(false) : account(true),
                          child: Text(
                            signed ? 'Join with a code' : 'Create an account',
                          ),
                        ),
                        if (signed)
                          TextButton(
                            onPressed: logout,
                            child: const Text('Sign out'),
                          ),
                      ]),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<String> get ids => people.keys.cast<String>().toList();
  String person(String id) => id == me ? 'You' : people[id] ?? 'Roommate';
  Widget when(String day, ValueChanged<String> change) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(Icons.calendar_month),
    title: Text(day),
    onTap: () async {
      final d = await showDatePicker(
        context: context,
        initialDate: DateTime.parse(day),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      if (d != null) change(date(d));
    },
  );
  void expense([Map? item, Map? bill]) {
    String amount = bill == null
            ? ''
            : (bill['amount'] / 100).toStringAsFixed(2),
        name = '',
        method = 'UPI',
        kind = 'General',
        mode = 'Equal',
        receipt = '',
        day = date(DateTime.now());
    final selected = ids;
    final int? neededCount = item?['remaining'] == null
        ? null
        : reservation(item!);
    int purchased = neededCount ?? 1;
    final amounts = <String, String>{};
    openPage(
      bill != null
          ? "Paid · ${bill['title']}"
          : item == null
          ? 'Add expense'
          : 'Buy ${item['title']}',
      (change, ctx) => stack([
        if (neededCount != null) ...[
          counter(
            'Buying',
            purchased,
            neededCount,
            (v) => change(() => purchased = v),
          ),
          sub(
            '${item!['remaining'] - purchased} left on the list after this purchase. Enter the total for the units bought.',
          ),
          gap,
        ],
        if (item == null && bill == null) ...[
          field('What did you pay for?', (v) => name = v),
          choose(kind, [
            'General',
            'Rent',
            'Electricity',
            'Water',
            'Wi-Fi',
            'Gas',
          ], (v) => change(() => kind = v)),
        ],
        field(
          'Total paid by you (₹)',
          (v) => amount = v,
          numeric: true,
          initial: amount,
        ),
        choose(method, [
          'UPI',
          'Cash',
          'Card',
          'Bank transfer',
        ], (v) => change(() => method = v)),
        when(day, (v) => change(() => day = v)),
        title('Split with', 17),
        gap,
        choose(
          mode,
          ['Equal', 'Exact amounts', 'Percentage'],
          (v) => change(() {
            mode = v;
            amounts.clear();
          }),
        ),
        for (final id in ids)
          if (mode == 'Equal')
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(person(id)),
              value: selected.contains(id),
              onChanged: (v) => change(() {
                if (v == true) {
                  selected.add(id);
                } else {
                  selected.remove(id);
                }
              }),
            )
          else
            KeyedSubtree(
              key: ValueKey(mode + id),
              child: field(
                '${person(id)} · ${mode == 'Percentage' ? '%' : '₹'}',
                (v) => amounts[id] = v,
                numeric: true,
              ),
            ),
        if (receipt != '') ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(
              base64Decode(receipt),
              height: 180,
              fit: BoxFit.contain,
            ),
          ),
          TextButton.icon(
            onPressed: () => change(() => receipt = ''),
            icon: Icon(Icons.delete_outline),
            label: const Text('Remove receipt'),
          ),
        ],
        TextButton.icon(
          onPressed: () async {
            final img = await ImagePicker().pickImage(
              source: ImageSource.gallery,
              maxWidth: 1100,
              imageQuality: 72,
            );
            if (img != null) {
              final encoded = base64Encode(await img.readAsBytes());
              if (encoded.length >= 2000000) {
                toast('Use a smaller receipt');
                return;
              }
              if (ctx.mounted) change(() => receipt = encoded);
            }
          },
          icon: Icon(Icons.receipt_long),
          label: Text(
            receipt.isEmpty
                ? 'Attach receipt (shared with participants)'
                : 'Receipt attached · Replace',
          ),
        ),
        submit(
          ctx,
          bill != null
              ? 'Record & advance one month'
              : item == null
              ? 'Save expense'
              : 'Restock & save expense',
          () {
            final total = cents(amount);
            if (total <= 0) {
              throw const FormatException('Enter a positive amount');
            }
            Map<String, int> shares = {};
            if (mode == 'Equal') {
              if (selected.isEmpty || total < selected.length) {
                throw const FormatException('Check amount and participants');
              }
              shares = divide(total, selected);
            } else {
              int sum = 0, allocated = 0;
              for (final id in ids) {
                final v = cents(amounts[id] ?? '');
                sum += v;
                final part = mode == 'Percentage'
                    ? (total * sum / 10000).round() - allocated
                    : v;
                allocated += part;
                if (part > 0) shares[id] = part;
              }
              if (sum != (mode == 'Percentage' ? 10000 : total)) {
                throw FormatException(
                  mode == 'Percentage'
                      ? 'Enter exactly 100%'
                      : 'Shares must match total',
                );
              }
            }
            return {
              'action': bill != null
                  ? 'paidBill'
                  : item == null
                  ? 'expense'
                  : 'buy',
              'id': bill?['id'] ?? item?['id'],
              'title': name,
              'kind': kind,
              'amount': total,
              'date': day,
              'method': method,
              'shares': shares,
              'receipt': receipt,
              if (neededCount != null) 'remaining': purchased,
            };
          },
        ),
      ]),
    );
  }

  int delta(Map x, String id) => x['payer'] == me
      ? (x['shares'][id] ?? 0) as int
      : x['payer'] == id
      ? -((x['shares'][me] ?? 0) as int)
      : 0;
  int repayment(Map x, String id) => x['confirmed'] != true
      ? 0
      : x['to'] == id && x['from'] == me
      ? x['amount']
      : x['from'] == id && x['to'] == me
      ? -x['amount']
      : 0;
  List<String> get others => ids.where((id) => id != me).toList();
  int balance(String id) =>
      list('expenses').fold<int>(0, (v, x) => v + delta(x, id)) +
      list('payments').fold<int>(0, (v, x) => v + repayment(x, id));
  void details(Map x) => openPage(
    x['title'],
    (_, ctx) => stack([
      title(cash(x['amount']), 30, emerald),
      sub('Paid by ${person(x['payer'])} · ${x['method']} · ${x['date']}'),
      gap,
      for (final id in x['shares'].keys)
        ListTile(
          title: Text(person(id)),
          trailing: title(cash(x['shares'][id]), 16),
        ),
      if (x['receipt'] != '')
        Image.memory(
          base64Decode(x['receipt']),
          errorBuilder: (_, e, s) => sub('Cannot display receipt'),
        ),
    ]),
  );
  void settle(String id) {
    String amount = (balance(id).abs() / 100).toStringAsFixed(2);
    openPage(
      people[id],
      (_, ctx) => stack([
        title(
          balance(id) < 0
              ? 'You owe ${cash(-balance(id))}'
              : 'Owes you ${cash(balance(id))}',
          22,
          emerald,
        ),
        gap,
        for (final x in list('expenses'))
          if (delta(x, id) != 0)
            line(
              Icons.receipt_long,
              x['title'],
              '${x['date']} · Tap for split',
              end: Text(cash(delta(x, id))),
              tap: () => details(x),
            ),
        for (final x in list('payments'))
          if (repayment(x, id) != 0)
            line(
              Icons.check,
              'Repayment',
              'Confirmed',
              end: Text(cash(repayment(x, id))),
            ),
        if (balance(id) < 0) ...[
          gap,
          sub('Record money already sent. Your roommate confirms receipt.'),
          gap,
          field(
            'Amount (₹)',
            (v) => amount = v,
            initial: amount,
            numeric: true,
          ),
          submit(
            ctx,
            'Report payment',
            () => {'action': 'pay', 'id': id, 'amount': cents(amount)},
          ),
        ],
      ]),
    );
  }

  Widget tabs(List<String> labels) => Wrap(
    spacing: 6,
    children: [
      for (int i = 0; i < labels.length; i++)
        ChoiceChip(
          showCheckmark: false,
          selectedColor: emerald,
          labelStyle: TextStyle(color: filter == i ? black : ink),
          label: Text(labels[i]),
          selected: filter == i,
          onSelected: (_) => setState(() => filter = i),
        ),
    ],
  );
  List<Widget> expenses() {
    final records = list(
      'expenses',
    ).where((x) => filter == 0 || !['General', 'Shopping'].contains(x['kind']));
    return [
      button('+   Add expense', () => expense()),
      gap,
      tabs(['History', 'Bills', 'Balances']),
      if (filter == 1) ...[
        gap,
        title('Monthly reminders', 18),
        gap,
        OutlinedButton.icon(
          onPressed: scheduleBill,
          icon: Icon(Icons.add),
          label: const Text('Schedule a bill'),
        ),
        for (final b in bills) billRow(b),
        gap,
        title('Paid bills', 18),
      ],
      gap,
      if (filter == 2) ...[
        sub('Tap a roommate to see the calculation or record a repayment.'),
        if (others.isEmpty)
          sub('Tap Add roommate on Home to invite someone or add a guest.'),
        for (final id in others)
          line(
            Icons.person_outline,
            people[id],
            balance(id) == 0
                ? 'Settled'
                : balance(id) < 0
                ? 'You owe'
                : 'Owes you',
            end: title(cash(balance(id).abs()), 17),
            tap: () => settle(id),
          ),
        for (final x in list('payments'))
          if ([x['from'], x['to']].contains(me))
            line(
              Icons.swap_horiz,
              '${person(x['from'])} → ${person(x['to'])}',
              '${cash(x['amount'])} · ${x['confirmed'] ? 'Confirmed' : 'Pending'}',
              tap: x['confirmed']
                  ? null
                  : () => confirmAction('Cancel this pending payment?', {
                      'action': 'decline',
                      'id': x['id'],
                    }),
              end: !x['confirmed'] && x['to'] == me
                  ? TextButton(
                      onPressed: () =>
                          request({'action': 'confirm', 'id': x['id']}),
                      child: const Text('Confirm'),
                    )
                  : null,
            ),
      ] else ...[
        if (records.isEmpty)
          sub('No payments recorded yet. Add a purchase or a paid bill.'),
        for (final x in records)
          line(
            Icons.receipt_long_outlined,
            x['title'],
            '${x['kind']} · ${x['date']}\nPaid by ${person(x['payer'])}',
            end: title(cash(x['amount']), 16),
            tap: () => details(x),
          ),
      ],
    ];
  }

  Widget counter(String label, int n, int max, ValueChanged<int> update) => Row(
    children: [
      Expanded(child: title(label, 15)),
      IconButton(
        onPressed: n > 1 ? () => update(n - 1) : null,
        icon: Icon(Icons.remove_circle_outline),
      ),
      Text('$n'),
      IconButton(
        onPressed: n < max ? () => update(n + 1) : null,
        icon: Icon(Icons.add_circle_outline),
      ),
    ],
  );
  Widget quantity(int? n, ValueChanged<int?> update) => stack([
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Specify quantity'),
      value: n != null,
      onChanged: (v) => update(v ? 1 : null),
    ),
    if (n != null) QuantityInput(initial: n, onChanged: update),
  ]);
  List<String> get roomNames => {
    'Kitchen',
    'Bathroom',
    'Bedroom',
    'Living room',
    'Study',
    ...((board['rooms'] as List?) ?? []).cast<String>(),
    ...list('items').map((i) => (i['room'] ?? i['category']) as String),
  }.where((r) => r != 'Other' && r != 'All').toList();

  void add(bool task, [Map? existing]) {
    int? qty;
    String customRoom = '';
    String name = existing?['title'] ?? '',
        owner = me,
        day = date(DateTime.now()),
        days = '7',
        category = existing?['room'] ?? existing?['category'] ?? 'Kitchen',
        status = existing?['status'] ?? 'Out';
    openPage(
      task
          ? 'Schedule a chore'
          : existing != null
          ? 'Edit item'
          : 'Add to HouseMart',
      (change, ctx) => stack([
        field(task ? 'Chore' : 'Item and size', (v) => name = v, initial: name),
        if (task) ...[
          choose(owner, ids, (v) => change(() => owner = v), labels: people),
          when(day, (v) => change(() => day = v)),
          field(
            'Rotate every (days)',
            (v) => days = v,
            numeric: true,
            initial: '7',
          ),
        ] else ...[
          choose(
            category,
            {...roomNames, category, 'Other'}.toList(),
            (v) => change(() => category = v),
          ),
          if (category == 'Other')
            field('New room name', (v) => customRoom = v),
          if (existing == null)
            choose(status, [
              'Out',
              'Low',
              'In stock',
            ], (v) => change(() => status = v)),
          if (existing == null && status != 'In stock')
            quantity(qty, (v) => change(() => qty = v)),
        ],
        submit(
          ctx,
          task
              ? 'Schedule'
              : existing != null
              ? 'Save changes'
              : 'Add item',
          () => {
            'action': task
                ? 'task'
                : existing != null
                ? 'editItem'
                : 'need',
            'title': name,
            'id': existing?['id'] ?? owner,
            'days': int.tryParse(days),
            'date': day,
            'room': category == 'Other' && customRoom.trim().isNotEmpty
                ? customRoom.trim()
                : category,
            'category': category,
            'remaining': qty,
            'status': status,
          },
        ),
      ]),
    );
  }

  List get needed =>
      list('items').where((x) => x['status'] != 'In stock').toList();
  String search = '', category = 'All';
  static const categories = {
    'All': Icons.grid_view_rounded,
    'Kitchen': Icons.kitchen_outlined,
    'Bathroom': Icons.shower_outlined,
    'Cleaning': Icons.cleaning_services_outlined,
    'Other': Icons.inventory_2_outlined,
  };
  Widget tileIcon(IconData icon) => Container(
    width: 48,
    height: 48,
    decoration: BoxDecoration(
      color: soft,
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: edge),
    ),
    child: Icon(icon, color: emerald, size: 23),
  );
  Widget quick(IconData icon, String label, VoidCallback tap) => Material(
    color: soft,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: tap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        child: Row(
          children: [
            Icon(icon, color: emerald, size: 21),
            const SizedBox(width: 8),
            Flexible(child: title(label, 15)),
          ],
        ),
      ),
    ),
  );
  int reservation(Map item) =>
      item['claims']?[me] ??
      (item['owner'] == me ? (item['remaining'] ?? 1) : 0);
  int available(Map item) {
    final Map? claims = item['claims'];
    return (item['remaining'] ?? 1) -
        (claims == null
            ? (item['owner'] == '' ? 0 : item['remaining'] ?? 1)
            : claims.values.fold<int>(0, (a, b) => a + (b as int)));
  }

  final selections = <String, int>{};
  void itemPage(Map item) {
    String status = item['status'];
    int? qty = item['remaining'];
    openPage(
      item['title'],
      (change, ctx) => stack([
        Container(
          height: 128,
          decoration: BoxDecoration(
            color: soft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Icon(
            categories[item['category']] ?? Icons.meeting_room_outlined,
            size: 70,
            color: emerald,
          ),
        ),
        gap,
        title(item['room'] ?? item['category'], 19),
        gap,
        if (item['remaining'] != null) ...[
          sub("${item['remaining']} needed · ${available(item)} available"),
          for (final entry in (item['claims'] as Map? ?? {}).entries)
            sub("${person(entry.key)} · ${entry.value} claimed"),
          gap,
        ],
        if (item['owner'] == '') ...[
          choose(status, [
            'Low',
            'Out',
            'In stock',
          ], (v) => change(() => status = v)),
          if (status != 'In stock') quantity(qty, (v) => change(() => qty = v)),
          sub('Low and out-of-stock items appear on the shared shopping list.'),
          gap,
          submit(
            ctx,
            'Update stock',
            () => {
              'action': 'stock',
              'id': item['id'],
              'remaining': qty,
              'status': status,
            },
          ),
        ] else if (reservation(item) > 0) ...[
          sub(
            'You claimed this item. Record the purchase to update stock and split the cost.',
          ),
          gap,
          button('Record purchase', () {
            Navigator.pop(ctx);
            expense(item);
          }),
          gap,
          submit(
            ctx,
            'Release claim',
            () => {'action': 'release', 'id': item['id']},
          ),
        ] else
          sub("${person(item['owner'])} is buying this item."),
        gap,
        title('Purchase history', 18),
        if (!list('expenses')
            .any((e) => e['kind'] == 'Shopping' && e['title'] == item['title']))
          sub('No purchases yet.'),
        for (final e in list('expenses'))
          if (e['kind'] == 'Shopping' && e['title'] == item['title'])
            line(
              Icons.receipt_long_outlined,
              person(e['payer']),
              e['date'],
              end: Text(cash(e['amount'])),
              tap: () => details(e),
            ),
      ]),
    );
  }

  Widget product(Map x) {
    final mine = reservation(x) > 0;
    final max = available(x);
    final free = !mine && max > 0;
    final counted = x['remaining'] != null;
    final picker = counted && free && filter == 0;
    final key = "${x['id']}:$max";
    final n = selections[key] ?? 0;
    void step(int delta) =>
        setState(() => selections[key] = (n + delta) % (max + 1));
    Future<void> claim() async {
      if (await request({
        'action': 'claim',
        'id': x['id'],
        if (counted) 'quantity': n,
      })) {
        selections.remove(key);
      }
    }

    return Material(
      color: soft,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => itemPage(x),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Icon(
                        categories[x['room'] ?? x['category']] ??
                            Icons.meeting_room_outlined,
                        color: emerald,
                        size: 30,
                      ),
                    ),
                  ),
                  Text(
                    x['title'],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    counted
                        ? (mine
                              ? "${reservation(x)} yours · $max free"
                              : max == x['remaining']
                              ? "$max needed · ${x['status']}"
                              : "$max of ${x['remaining']} free")
                        : free
                        ? x['status']
                        : mine
                        ? 'Claimed by you'
                        : "By ${person(x['owner'])}",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: muted, fontSize: 12),
                  ),
                  if (picker && max > 1)
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Decrease claim',
                          constraints: const BoxConstraints.tightFor(
                            width: 36,
                            height: 42,
                          ),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.remove, size: 20),
                          onPressed: () => step(-1),
                        ),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: title(n == 0 ? '0 · All' : '$n', 15),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Increase claim',
                          constraints: const BoxConstraints.tightFor(
                            width: 36,
                            height: 42,
                          ),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          icon: Icon(Icons.add, size: 20),
                          onPressed: () => step(1),
                        ),
                      ],
                    )
                  else
                    const SizedBox(height: 10),
                  if (picker && max > 1)
                    TextButton(
                      onPressed: () => openPage(
                        'Set claim quantity',
                        (change, ctx) => stack([
                          sub('Available: $max'),
                          QuantityInput(
                            initial: n == 0 ? max : n,
                            onChanged: (v) => change(
                              () => selections[key] = (v ?? 0).clamp(0, max),
                            ),
                          ),
                          button('Set quantity', () {
                            Navigator.pop(ctx);
                            setState(() {});
                          }),
                        ]),
                      ),
                      child: const Text('Set quantity'),
                    ),
                  SizedBox(
                    height: 36,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: emerald,
                      ),
                      onPressed: mine
                          ? () => expense(x)
                          : free && filter == 0
                          ? claim
                          : () => itemPage(x),
                      child: Text(
                        mine
                            ? 'Bought'
                            : !free
                            ? 'Details'
                            : filter == 0
                            ? (picker
                                  ? (n == 0 ? 'Claim all' : 'Claim $n')
                                  : 'Claim')
                            : 'Edit stock',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                tooltip: 'Edit item',
                onPressed: () => add(false, x),
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> mart() {
    final rows = (filter == 0 ? needed : list('items'))
        .where(
          (x) =>
              (category == 'All' || category == (x['room'] ?? x['category'])) &&
              x['title'].toString().toLowerCase().contains(
                search.toLowerCase().trim(),
              ),
        )
        .toList();
    return [
      TextFormField(
        initialValue: search,
        decoration: const InputDecoration(
          hintText: 'Search household items',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (v) => setState(() => search = v),
      ),
      gap,
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final c in ['All', ...roomNames])
              Padding(
                padding: const EdgeInsets.only(right: 18),
                child: InkWell(
                  onTap: () => setState(() => category = c),
                  child: Column(
                    children: [
                      tileIcon(categories[c] ?? Icons.meeting_room_outlined),
                      const SizedBox(height: 6),
                      Text(
                        c,
                        style: TextStyle(
                          fontSize: 12,
                          color: category == c ? emerald : muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
      gap,
      tabs(['Shopping (${needed.length})', 'Inventory']),
      gap,
      if (rows.isEmpty) ...[
        const SizedBox(height: 24),
        Center(
          child: title(
            search.isNotEmpty || category != 'All'
                ? 'No matching items'
                : filter == 0
                ? 'Your list is clear'
                : 'Start your inventory',
            19,
          ),
        ),
        gap,
        sub(
          'Add an item or mark it low in Inventory to let your roommates know what to buy.',
        ),
        gap,
        button('Add item', () => add(false)),
      ] else
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: rows.length,
          gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 225,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: MediaQuery.textScalerOf(context).scale(15) > 18
                ? 300
                : 258,
          ),
          itemBuilder: (_, i) => product(rows[i]),
        ),
    ];
  }

  List<Widget> chores() => [
    button('+   New chore', () => add(true)),
    gap,
    sub('On completion, the next roommate takes a turn in joining order.'),
    gap,
    for (final x in list('chores'))
      line(
        Icons.cleaning_services_outlined,
        x['title'],
        '${person(x['owner'])} · ${x['due']}\nEvery ${x['days']} days',
        end: x['owner'] == me || admin && guests.containsKey(x['owner'])
            ? OutlinedButton(
                onPressed: () => request({'action': 'done', 'id': x['id']}),
                child: const Text('Done'),
              )
            : null,
      ),
  ];
  bool get admin => ids.first == me;
  Map get guests => board['invites'] ?? {};
  void copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) toast('Invitation code copied');
  }

  void invite() => openPage(
    'Add roommate',
    (change, ctx) => stack([
      title('Invite a new member', 18),
      gap,
      sub(
        'Ask them to open RoomSync, register, then select “Join with a code”. Anyone with this code can view household activity.',
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: SelectableText(data['code']),
        trailing: IconButton(
          tooltip: 'Copy household code',
          icon: Icon(Icons.copy),
          onPressed: () => copyCode(data['code']),
        ),
      ),
      button('Copy invite code', () => copyCode(data['code'])),
      gap,
      const Divider(),
      gap,
      if (admin) ...[
        title('Include someone without an account', 18),
        gap,
        sub(
          'Split expenses and assign chores now. When they register, share their personal code from Profile instead of the general code.',
        ),
        gap,
        OutlinedButton.icon(
          onPressed: () {
            Navigator.pop(ctx);
            nameForm(true);
          },
          icon: Icon(Icons.person_add_alt),
          label: const Text('Add by name'),
        ),
      ] else
        sub('The household creator can also add guests by name.'),
      if (guests.isNotEmpty && admin) ...[
        gap,
        title('Personal invitations', 17),
        for (final id in guests.keys)
          line(
            Icons.person_outline,
            people[id],
            'Copy one-time code',
            tap: () => copyCode("${data['code']}:${guests[id]}"),
            end: Icon(Icons.copy),
          ),
      ],
    ]),
  );
  void nameForm(bool guest) {
    String value = guest ? '' : board['title'];
    openPage(
      guest ? 'Add a guest' : 'Rename home',
      (change, ctx) => stack([
        field(
          guest ? 'Roommate name' : 'Household name',
          (s) => value = s,
          initial: value,
        ),
        if (guest) ...[
          sub(
            'This guest appears in splits immediately. Only the creator can copy their personal invitation from Profile.',
          ),
          gap,
        ],
        submit(
          ctx,
          guest ? 'Add roommate' : 'Save name',
          () => {'action': guest ? 'guest' : 'rename', 'title': value},
        ),
      ]),
    );
  }

  void guestInfo(String id) {
    final code = "${data['code']}:${guests[id]}";
    openPage(
      people[id],
      (change, ctx) => stack([
        sub(
          'Only share this code with ${people[id]}. Whoever uses it inherits their balance and chores. The code works once.',
        ),
        gap,
        SelectableText(code),
        gap,
        button('Copy personal code', () => copyCode(code)),
        gap,
        sub(
          'You can remove a guest before they have any expenses or assignments.',
        ),
        TextButton(
          onPressed: () => confirmAction('Remove this guest?', {
            'action': 'cancelGuest',
            'id': id,
          }, ctx),
          child: const Text('Remove unused guest'),
        ),
      ]),
    );
  }

  Future<void> confirmAction(
    String question,
    Map payload, [
    BuildContext? parent,
  ]) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (result == true &&
        await request(payload) &&
        parent != null &&
        parent.mounted) {
      Navigator.pop(parent);
    }
  }

  void scheduleBill() {
    String name = '', amount = '', kind = 'Rent', due = date(DateTime.now());
    openPage(
      'Monthly bill',
      (change, ctx) => stack([
        field('Bill name', (v) => name = v),
        choose(kind, [
          'Rent',
          'Electricity',
          'Water',
          'Wi-Fi',
          'Gas',
        ], (v) => change(() => kind = v)),
        field('Expected total (₹)', (v) => amount = v, numeric: true),
        sub('First due date'),
        when(due, (v) => change(() => due = v)),
        sub(
          'Appears on Home seven days before the due date. Balances change only when someone records a payment.',
        ),
        gap,
        submit(
          ctx,
          'Schedule monthly bill',
          () => {
            'action': 'bill',
            'title': name,
            'date': due,
            'amount': cents(amount),
            'kind': kind,
          },
        ),
      ]),
    );
  }

  List get bills =>
      [...list('bills')]..sort((a, b) => a['due'].compareTo(b['due']));
  Widget billRow(Map b) {
    final overdue = b['due'].toString().compareTo(date(DateTime.now())) < 0;
    return line(
      Icons.event_repeat,
      b['title'],
      "${cash(b['amount'])} · ${overdue ? 'Overdue' : 'Due'} ${b['due']}",
      tap: () => expense(null, b),
      end: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: () => expense(null, b),
            child: const Text('Paid'),
          ),
          if (admin)
            IconButton(
              tooltip: 'Stop monthly reminder',
              icon: Icon(Icons.more_horiz),
              onPressed: () => confirmAction('Stop this monthly reminder?', {
                'action': 'stopBill',
                'id': b['id'],
              }),
            ),
        ],
      ),
    );
  }

  String photo(String id) => board['photos']?[id] ?? '';
  Widget avatar(String value) => CircleAvatar(
    radius: 35,
    backgroundColor: soft,
    child: value.isEmpty
        ? Icon(Icons.person, color: emerald, size: 34)
        : ClipOval(
            child: Image.memory(
              base64Decode(value),
              width: 70,
              height: 70,
              fit: BoxFit.cover,
              errorBuilder: (_, e, t) => Icon(Icons.person),
            ),
          ),
  );
  void editProfile() {
    String value = photo(me), name = data['name'];
    openPage(
      'Edit profile',
      (change, ctx) => stack([
        Center(child: avatar(value)),
        TextButton(
          onPressed: () async {
            final file = await ImagePicker().pickImage(
              source: ImageSource.gallery,
              maxWidth: 420,
              maxHeight: 420,
              imageQuality: 78,
            );
            if (file == null) return;
            final image = base64Encode(await file.readAsBytes());
            if (image.length >= 500000) {
              toast('Choose a smaller picture');
              return;
            }
            if (ctx.mounted) change(() => value = image);
          },
          child: Text(value.isEmpty ? 'Add picture' : 'Change picture'),
        ),
        if (value.isNotEmpty)
          TextButton(
            onPressed: () => change(() => value = ''),
            child: const Text('Remove picture'),
          ),
        field('Display name', (v) => name = v, initial: name),
        sub('Your picture and display name are shared across all your houses.'),
        gap,
        submit(
          ctx,
          'Save profile',
          () => {'action': 'profile', 'title': name, 'photo': value},
        ),
      ]),
    );
  }

  void themes() => openPage(
    'Appearance',
    (change, ctx) => stack([
      sub('Choose a theme for this device.'),
      gap,
      for (final entry in palettes.entries)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: title(entry.key, 16),
          subtitle: Row(
            children: [
              for (final c in entry.value)
                Container(
                  width: 23,
                  height: 19,
                  margin: const EdgeInsets.only(right: 4, top: 6),
                  decoration: BoxDecoration(
                    color: Color(c),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: edge),
                  ),
                ),
            ],
          ),
          trailing: Icon(
            entry.key == appearance.value
                ? Icons.check_circle
                : Icons.circle_outlined,
            color: emerald,
          ),
          onTap: () async {
            appearance.value = entry.key;
            await store.write(key: 'appearance', value: entry.key);
          },
        ),
    ]),
  );
  void help() => openPage(
    'Help centre',
    (change, ctx) => stack([
      for (final e in {
        'How do I add a roommate?': 'Profile → Houses / Rooms → Add roommate. Share the household code privately, or add a guest by name and send their personal code later.',
        'How do partial purchases work?': 'In HouseMart, turn on Specify quantity. Claim the item, tap Bought and choose how many you bought. The rest stays on the list.',
        'Who can see receipts?': 'The payer and the people in the split can view the image under Expenses. The household can see the expense summary.',
        'How do I settle up?': 'Open Balances, choose a person and record a payment you already sent. The recipient must confirm it.',
        'How do I change accounts?': 'Switch account signs you out. Use the other account’s email and password or its Google login.',
      }.entries)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: title(e.key, 16),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: sub(e.value),
            ),
          ],
        ),
      gap,
      button('Customer care', support),
    ]),
  );
  Options get credentials =>
      Options(headers: {'Authorization': 'Bearer $token'});
  void support() {
    String topic = 'Account', message = '';
    bool sending = false;
    openPage(
      'Customer care',
      (change, ctx) => stack([
        sub(
          'Requests go to this installation’s support database. Live chat and email delivery are unavailable. Never include passwords or payment details.',
        ),
        gap,
        choose(topic, [
          'Account',
          'HouseMart',
          'Expenses',
          'Chores',
          'Other',
        ], (v) => change(() => topic = v)),
        TextField(
          maxLength: 2000,
          minLines: 4,
          maxLines: 8,
          onChanged: (v) => message = v,
          decoration: const InputDecoration(labelText: 'Describe the problem'),
        ),
        gap,
        button(
          sending ? 'Saving…' : 'Submit request',
          sending
              ? null
              : () async {
                  if (message.trim().isEmpty) {
                    toast('Describe the problem first');
                    return;
                  }
                  change(() => sending = true);
                  try {
                    await dio.post(
                      '/support',
                      options: credentials,
                      data: {'topic': topic, 'message': message},
                    );
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      tickets();
                    }
                  } on DioException {
                    if (ctx.mounted) change(() => sending = false);
                    toast('Could not save request');
                  }
                },
        ),
        TextButton(onPressed: tickets, child: const Text('My requests')),
      ]),
    );
  }

  void tickets() {
    final result = dio.get('/support', options: credentials);
    openPage(
      'My requests',
      (change, ctx) => FutureBuilder(
        future: result,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return sub('Unable to load requests. Please try again.');
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final entries = snapshot.data!.data as List;
          return stack([
            if (entries.isEmpty) sub('No requests yet.'),
            for (final x in entries)
              ExpansionTile(
                title: title(x['topic'], 16),
                subtitle: sub(
                  "${x['status']} · ${x['createdAt'].substring(0, 10)}",
                ),
                children: [
                  SelectableText(x['message']),
                  if (x['reply'] != null) sub(x['reply']),
                  gap,
                ],
              ),
          ]);
        },
      ),
    );
  }

  void switchUser() {
    logout();
    account(false, switching: true);
  }

  void settings() => openPage(
    'Settings',
    (change, ctx) => stack([
      title('Account', 18),
      line(
        Icons.person_outline,
        'Edit profile',
        data['email'] ?? '',
        tap: editProfile,
      ),
      line(Icons.palette_outlined, 'Appearance', appearance.value, tap: themes),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: title('Hide Home balance', 16),
        subtitle: sub('Mask the amount on this device'),
        value: masked,
        onChanged: (v) {
          change(() => masked = v);
          setState(() {});
          store.write(key: 'mask', value: '$v');
        },
      ),
      gap,
      title('Help & support', 18),
      line(Icons.help_outline, 'Help centre', 'Common questions', tap: help),
      line(
        Icons.support_agent,
        'Customer care',
        'Submit a private request',
        tap: support,
      ),
      line(
        Icons.inbox_outlined,
        'My requests',
        'Check status and replies',
        tap: tickets,
      ),
      line(
        Icons.lock_outline,
        'Privacy',
        'What roommates can see',
        tap: () => openPage(
          'Privacy',
          (c, ctx) => sub(
            'Household members can see your display name, picture, tasks, shopping activity and expense breakdowns. Receipt images are limited to the payer and split participants. Support requests are stored on this server and can be read by its operator.',
          ),
        ),
      ),
      gap,
      button('Switch account', switchUser),
      TextButton(onPressed: logout, child: const Text('Log out')),
    ]),
  );
  bool masked = false;
  List<Widget> profile() => [
    Row(
      children: [
        avatar(photo(me)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title(data['name'], 20), sub(data['email'] ?? '')],
          ),
        ),
        IconButton(
          tooltip: 'Edit profile',
          onPressed: editProfile,
          icon: Icon(Icons.edit_outlined),
        ),
      ],
    ),
    line(
      Icons.settings_outlined,
      'Settings',
      'Appearance, help and accounts',
      tap: settings,
      end: Icon(Icons.chevron_right),
    ),
    line(
      Icons.home_work_outlined,
      'Houses / Rooms',
      board['title'],
      tap: houses,
      end: Icon(Icons.chevron_right),
    ),
  ];
  void houses() => openPage(
    'Houses / Rooms',
    (change, ctx) => ValueListenableBuilder(
      valueListenable: houseChanges,
      builder: (context, version, child) => stack([
        title('Your houses', 18),
        gap,
        for (final house
            in (data['houses'] ??
                [
                  {
                    'code': data['code'],
                    'title': board['title'],
                    'count': ids.length,
                  },
                ]))
          line(
            Icons.home_outlined,
            house['title'],
            "${house['count']} members · ${house['code'] == data['code'] ? 'Active' : 'Tap to switch'}",
            end: house['code'] == data['code']
                ? Icon(Icons.check_circle, color: emerald)
                : Icon(Icons.chevron_right),
            tap: house['code'] == data['code']
                ? null
                : () => request({'action': 'switch', 'code': house['code']}),
          ),
        gap,
        button('Add house', () => household(true)),
        gap,
        OutlinedButton(
          onPressed: () => household(false),
          child: const Text('Join with a code'),
        ),
        gap,
        const Divider(),
        gap,
        title(board['title'], 21),
        sub('Expenses, items and chores belong to this house.'),
        gap,
        button('+   Add roommate', invite),
        gap,
        if (admin)
          line(
            Icons.edit_outlined,
            'Rename household',
            board['title'],
            tap: () => nameForm(false),
          ),
        title('Roommates (${ids.length})', 19),
        for (final id in ids)
          line(
            Icons.person_outline,
            people[id],
            "${id == me ? 'You · ' : ''}${id == ids.first
                ? 'Creator'
                : guests.containsKey(id)
                ? 'Guest'
                : 'Member'}",
            leading: photo(id).isEmpty
                ? null
                : SizedBox.square(dimension: 42, child: avatar(photo(id))),
            tap: guests.containsKey(id) && admin
                ? () => guestInfo(id)
                : id == me
                ? null
                : () => settle(id),
            end: guests.containsKey(id) && admin
                ? Icon(Icons.key)
                : id != me
                ? Icon(Icons.chevron_right)
                : null,
          ),
      ]),
    ),
  );

  void balances() {
    go(2);
    setState(() => filter = 2);
  }

  List<Widget> home() {
    final total = others.fold<int>(0, (a, id) => a + balance(id));
    final tasks = list('chores')
        .where(
          (x) =>
              x['owner'] == me &&
              x['due'].toString().compareTo(date(DateTime.now())) <= 0,
        )
        .length;
    return [
      Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 6, 16),
        decoration: BoxDecoration(
          color: soft,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  sub(
                    total < 0
                        ? 'Net payable'
                        : total > 0
                        ? 'Net receivable'
                        : 'Net balance',
                  ),
                  title(masked ? "••••" : cash(total.abs()), 27),
                  gap,
                  InkWell(
                    onTap: balances,
                    child: title('Balances →', 15, emerald),
                  ),
                ],
              ),
            ),
            const Expanded(child: SizedBox(height: 150, child: Cottage())),
          ],
        ),
      ),
      gap,
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 9,
        crossAxisSpacing: 9,
        mainAxisExtent: MediaQuery.textScalerOf(context).scale(15) > 18
            ? 96
            : 68,
        children: [
          quick(Icons.add_rounded, 'Expense', () => expense()),
          quick(Icons.person_add_alt, 'Invite', invite),
          quick(Icons.shopping_bag_outlined, 'Add item', () => add(false)),
          quick(Icons.task_alt, 'Chore', () => add(true)),
        ],
      ),
      const SizedBox(height: 24),
      line(
        Icons.group_outlined,
        'Roommates · ${people.length}',
        people.values.take(3).join(', '),
        tap: houses,
        end: Icon(Icons.chevron_right),
      ),
      for (final b in bills)
        if (b['due'].toString().compareTo(
              date(DateTime.now().add(const Duration(days: 7))),
            ) <=
            0)
          billRow(b),
      gap,
      title('Around the house', 18),
      line(
        Icons.shopping_basket_outlined,
        'Shopping list',
        '${needed.length} items needed',
        tap: () => go(1),
        end: Icon(Icons.chevron_right),
      ),
      line(
        Icons.task_alt,
        'My chores',
        '$tasks due today or overdue',
        tap: () => go(3),
        end: Icon(Icons.chevron_right),
      ),
      for (final x in list('payments'))
        if (!x['confirmed'] && x['to'] == me)
          line(
            Icons.payments_outlined,
            'Confirm repayment',
            '${person(x['from'])} · ${cash(x['amount'])}',
            tap: balances,
          ),
      gap,
      title('Recent activity', 18),
      gap,
      for (final x in list('history').take(5))
        Padding(padding: const EdgeInsets.only(bottom: 12), child: sub(x)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final index = ref.watch(page);
    final width = MediaQuery.sizeOf(context).width;
    final wide =
        width >= 740 &&
        MediaQuery.sizeOf(context).height >= 510 &&
        board.isNotEmpty;
    final names = ['Home', 'HouseMart', 'Expenses', 'Chores', 'Profile'];
    final icons = [
      Icons.home_rounded,
      Icons.shopping_basket_outlined,
      Icons.account_balance_wallet_outlined,
      Icons.check_circle_outline,
      Icons.person_outline,
    ];
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            if (wide)
              NavigationRail(
                extended: width >= 1024,
                selectedIndex: index,
                onDestinationSelected: go,
                labelType: width >= 1024
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                destinations: [
                  for (int i = 0; i < 5; i++)
                    NavigationRailDestination(
                      icon: Icon(icons[i]),
                      label: Text(names[i]),
                    ),
                ],
              ),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : board.isEmpty
                  ? welcome()
                  : RefreshIndicator(
                      onRefresh: () async {
                        await request();
                      },
                      child: ListView(
                        key: ValueKey(index),
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          width < 380 ? 14 : 22,
                          18,
                          width < 380 ? 14 : 22,
                          20,
                        ),
                        children: [
                          if (index != 0)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: title(board['title'], 22, emerald),
                            ),
                          Row(
                            children: [
                              Expanded(
                                child: index == 0
                                    ? Align(
                                        alignment: Alignment.centerLeft,
                                        child: PopupMenuButton<String>(
                                          tooltip: 'Switch house',
                                          onSelected: (code) {
                                            if (code == 'add') {
                                              household(true);
                                            } else if (code == 'join') {
                                              household(false);
                                            } else if (code != data['code']) {
                                              request({
                                                'action': 'switch',
                                                'code': code,
                                              });
                                            }
                                          },
                                          itemBuilder: (_) => [
                                            for (final house
                                                in (data['houses'] ??
                                                    [
                                                      {
                                                        'code': data['code'],
                                                        'title': board['title'],
                                                      },
                                                    ]))
                                              PopupMenuItem<String>(
                                                value: house['code'],
                                                child: Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        house['title'],
                                                      ),
                                                    ),
                                                    if (house['code'] ==
                                                        data['code'])
                                                      const Icon(Icons.check),
                                                  ],
                                                ),
                                              ),
                                            const PopupMenuDivider(),
                                            const PopupMenuItem(
                                              value: 'add',
                                              child: Text('Add house'),
                                            ),
                                            const PopupMenuItem(
                                              value: 'join',
                                              child: Text('Join with code'),
                                            ),
                                          ],
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Flexible(
                                                child: title(
                                                  board['title'],
                                                  28,
                                                ),
                                              ),
                                              const Icon(Icons.expand_more),
                                            ],
                                          ),
                                        ),
                                      )
                                    : title(names[index], 28),
                              ),
                              if (index == 1)
                                IconButton.filled(
                                  tooltip: 'Add item',
                                  onPressed: () => add(false),
                                  icon: Icon(Icons.add),
                                )
                              else if (index == 0)
                                IconButton(
                                  tooltip: 'Profile',
                                  onPressed: () => go(4),
                                  icon: SizedBox.square(
                                    dimension: 40,
                                    child: avatar(photo(me)),
                                  ),
                                ),
                            ],
                          ),
                          gap,
                          if (wide && index == 0) ...[
                            Builder(
                              builder: (_) {
                                final cards = home();
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: stack(cards.take(3).toList()),
                                    ),
                                    const SizedBox(width: 24),
                                    Expanded(
                                      child: stack(cards.skip(3).toList()),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ] else
                            ...[home, mart, expenses, chores, profile][index](),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide || board.isEmpty
          ? null
          : NavigationBar(
              height: 66,
              labelBehavior: width < 355
                  ? NavigationDestinationLabelBehavior.onlyShowSelected
                  : NavigationDestinationLabelBehavior.alwaysShow,
              backgroundColor: black,
              indicatorColor: emerald.withValues(alpha: .12),
              selectedIndex: index,
              onDestinationSelected: go,
              destinations: [
                for (int i = 0; i < 5; i++)
                  NavigationDestination(
                    icon: Icon(icons[i], color: index == i ? emerald : muted),
                    label: names[i],
                  ),
              ],
            ),
    );
  }
}

class QuantityInput extends StatefulWidget {
  final int initial;
  final ValueChanged<int?> onChanged;
  const QuantityInput({
    super.key,
    required this.initial,
    required this.onChanged,
  });
  @override
  State<QuantityInput> createState() => _QuantityInputState();
}

class _QuantityInputState extends State<QuantityInput> {
  late final controller = TextEditingController(
    text: widget.initial.toString(),
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void adjust(int delta) {
    final next = (widget.initial + delta).clamp(1, 9999);
    controller.text = '$next';
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      selectAllOnFocus: true,
      onTap: () => controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: controller.text.length,
      ),
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(4),
      ],
      textAlign: TextAlign.center,
      onChanged: (v) => widget.onChanged(int.tryParse(v) ?? 0),
      decoration: InputDecoration(
        labelText: 'Quantity needed',
        errorText: widget.initial == 0 ? 'Enter 1–9999' : null,
        prefixIcon: IconButton(
          onPressed: widget.initial <= 1 ? null : () => adjust(-1),
          icon: Icon(Icons.remove),
        ),
        suffixIcon: IconButton(
          onPressed: widget.initial >= 9999 ? null : () => adjust(1),
          icon: Icon(Icons.add),
        ),
      ),
    ),
  );
}
