import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: AxivaConfig.supabaseUrl,
    anonKey: AxivaConfig.supabaseAnonKey,
  );
  runApp(const AxivaApp());
}

final supabase = Supabase.instance.client;
const violet = Color(0xFF8B5CF6);
const navy = Color(0xFF101024);

class AxivaApp extends StatelessWidget {
  const AxivaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AXIVA',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: navy,
      colorScheme: ColorScheme.fromSeed(seedColor: violet, brightness: Brightness.dark),
      appBarTheme: const AppBarTheme(backgroundColor: navy, elevation: 0),
      useMaterial3: true,
    ),
    home: const AuthGate(),
  );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: supabase.auth.onAuthStateChange,
    builder: (context, snapshot) {
      if (supabase.auth.currentUser == null) return const LoginPage();
      return const HomePage();
    },
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(), password = TextEditingController(), username = TextEditingController();
  bool create = false, busy = false;
  String? error;
  Future<void> submit() async {
    setState(() { busy = true; error = null; });
    try {
      if (create) {
        final result = await supabase.auth.signUp(email: email.text.trim(), password: password.text);
        if (result.user != null) {
          await supabase.from('profiles').upsert({
            'id': result.user!.id,
            'username': username.text.trim().isEmpty ? email.text.split('@').first : username.text.trim(),
            'display_name': username.text.trim().isEmpty ? 'New AXIVA user' : username.text.trim(),
          });
        }
      } else {
        await supabase.auth.signInWithPassword(email: email.text.trim(), password: password.text);
      }
    } catch (e) { setState(() => error = e.toString()); }
    if (mounted) setState(() => busy = false);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Icon(Icons.blur_on, color: violet, size: 64),
        const Text('AXIVA', textAlign: TextAlign.center, style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, letterSpacing: 4, color: Colors.white)),
        const Text('Connect Beyond Boundaries.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
        const SizedBox(height: 32),
        if (create) TextField(controller: username, decoration: const InputDecoration(labelText: 'Username / Display name', border: OutlineInputBorder())),
        if (create) const SizedBox(height: 12),
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder())),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.redAccent))),
        const SizedBox(height: 18),
        FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Please wait…' : create ? 'Create account' : 'Log in')),
        TextButton(onPressed: () => setState(() { create = !create; error = null; }), child: Text(create ? 'Already have an account? Log in' : 'New here? Create an account')),
      ],
    ))),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}
class _HomePageState extends State<HomePage> {
  int tab = 0;
  final pages = const [FeedPage(), ExplorePage(), CreatePostPage(), ProfilePage()];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AXIVA', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 3, color: violet)),
      actions: [IconButton(onPressed: () async { await supabase.auth.signOut(); }, icon: const Icon(Icons.logout))]),
    body: pages[tab],
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab, onDestinationSelected: (v) => setState(() => tab = v),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
        NavigationDestination(icon: Icon(Icons.search), label: 'Explore'),
        NavigationDestination(icon: Icon(Icons.add_box_outlined), label: 'Create'),
        NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
      ],
    ),
  );
}

class FeedPage extends StatefulWidget {
  const FeedPage({super.key});
  @override
  State<FeedPage> createState() => _FeedPageState();
}
class _FeedPageState extends State<FeedPage> {
  late Future<List<Map<String, dynamic>>> posts;
  @override
  void initState() { super.initState(); posts = load(); }
  Future<List<Map<String, dynamic>>> load() async => await supabase.from('posts')
    .select('id, caption, media_url, media_type, created_at, profiles(username, display_name, avatar_url)')
    .eq('is_hidden', false).order('created_at', ascending: false).limit(50);
  Future<void> refresh() async => setState(() => posts = load());
  Future<void> like(String id) async {
    await supabase.from('likes').upsert({'post_id': id, 'user_id': supabase.auth.currentUser!.id});
    await refresh();
  }
  @override
  Widget build(BuildContext context) => RefreshIndicator(onRefresh: refresh, child: FutureBuilder(
    future: posts, builder: (context, snap) {
      if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
      if (snap.hasError) return Center(child: Text('Could not load feed: ${snap.error}'));
      final items = snap.data ?? [];
      if (items.isEmpty) return const Center(child: Text('Welcome to AXIVA. Be the first to share a post!'));
      return ListView.builder(itemCount: items.length, itemBuilder: (context, i) {
        final p = items[i], profile = p['profiles'] as Map<String, dynamic>?;
        return Card(color: const Color(0xFF1A1932), margin: const EdgeInsets.fromLTRB(12, 8, 12, 8), clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ListTile(leading: const CircleAvatar(backgroundColor: violet, child: Icon(Icons.person)),
              title: Text(profile?['display_name'] ?? profile?['username'] ?? 'AXIVA User'),
              subtitle: Text('@${profile?['username'] ?? 'user'}')),
            if (p['media_url'] != null) Image.network(p['media_url'], width: double.infinity, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox(height: 160, child: Center(child: Text('Media unavailable')))),
            if (p['caption'] != null) Padding(padding: const EdgeInsets.all(12), child: Text(p['caption'])),
            Row(children: [
              IconButton(onPressed: () => like(p['id']), icon: const Icon(Icons.favorite_border)),
              IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CommentsPage(postId: p['id']))), icon: const Icon(Icons.mode_comment_outlined)),
              const Spacer(),
              IconButton(onPressed: () async {
                await supabase.from('reports').insert({'reporter_id': supabase.auth.currentUser!.id, 'post_id': p['id'], 'reason': 'User report'});
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report submitted')));
              }, icon: const Icon(Icons.flag_outlined)),
            ])
          ]));
      });
    }));
}

class ExplorePage extends StatelessWidget {
  const ExplorePage({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: supabase.from('profiles').select('username, display_name, bio').limit(100),
    builder: (context, snap) {
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      final users = snap.data as List;
      return ListView(children: users.map((u) => ListTile(leading: const CircleAvatar(child: Icon(Icons.person)),
        title: Text(u['display_name'] ?? ''), subtitle: Text('@${u['username'] ?? ''}'))).toList());
    });
}

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({super.key});
  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}
class _CreatePostPageState extends State<CreatePostPage> {
  final caption = TextEditingController();
  bool busy = false;
  Future<void> publish() async {
    setState(() => busy = true);
    try {
      await supabase.from('posts').insert({'user_id': supabase.auth.currentUser!.id, 'caption': caption.text.trim(), 'media_type': 'text'});
      caption.clear();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Post published')));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'))); }
    if (mounted) setState(() => busy = false);
  }
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.all(20), child: Column(children: [
    const Text('Create a post', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
    const SizedBox(height: 16),
    TextField(controller: caption, maxLines: 6, decoration: const InputDecoration(hintText: 'What would you like to share?', border: OutlineInputBorder())),
    const SizedBox(height: 16),
    SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : publish, child: Text(busy ? 'Publishing…' : 'Publish'))),
    const SizedBox(height: 8),
    const Text('Photo/video upload interface is scaffolded for the next integration step.', style: TextStyle(color: Colors.white54)),
  ]));
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}
class _ProfilePageState extends State<ProfilePage> {
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: supabase.from('profiles').select().eq('id', supabase.auth.currentUser!.id).maybeSingle(),
    builder: (context, snap) {
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      final p = snap.data ?? {};
      return ListView(padding: const EdgeInsets.all(20), children: [
        const CircleAvatar(radius: 42, backgroundColor: violet, child: Icon(Icons.person, size: 42)),
        const SizedBox(height: 12),
        Text(p['display_name'] ?? 'AXIVA User', textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        Text('@${p['username'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)),
        const SizedBox(height: 12),
        Text(p['bio'] ?? '', textAlign: TextAlign.center),
        const SizedBox(height: 24),
        OutlinedButton.icon(onPressed: () => showDialog(context: context, builder: (_) => EditProfileDialog(profile: p)), icon: const Icon(Icons.edit), label: const Text('Edit profile')),
      ]);
    });
}

class EditProfileDialog extends StatefulWidget {
  final Map<String, dynamic> profile;
  const EditProfileDialog({super.key, required this.profile});
  @override
  State<EditProfileDialog> createState() => _EditProfileDialogState();
}
class _EditProfileDialogState extends State<EditProfileDialog> {
  late final name = TextEditingController(text: widget.profile['display_name'] ?? '');
  late final bio = TextEditingController(text: widget.profile['bio'] ?? '');
  @override
  Widget build(BuildContext context) => AlertDialog(title: const Text('Edit profile'), content: Column(mainAxisSize: MainAxisSize.min, children: [
    TextField(controller: name, decoration: const InputDecoration(labelText: 'Display name')),
    TextField(controller: bio, decoration: const InputDecoration(labelText: 'Bio')),
  ]), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
    FilledButton(onPressed: () async {
      await supabase.from('profiles').update({'display_name': name.text, 'bio': bio.text}).eq('id', supabase.auth.currentUser!.id);
      if (context.mounted) Navigator.pop(context);
    }, child: const Text('Save'))]);
}

class CommentsPage extends StatefulWidget {
  final String postId;
  const CommentsPage({super.key, required this.postId});
  @override
  State<CommentsPage> createState() => _CommentsPageState();
}
class _CommentsPageState extends State<CommentsPage> {
  final text = TextEditingController();
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Comments')), body: Column(children: [
    Expanded(child: FutureBuilder(future: supabase.from('comments').select('body, created_at, profiles(username)').eq('post_id', widget.postId).order('created_at'),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return ListView(children: (snap.data as List).map((c) => ListTile(title: Text(c['body']), subtitle: Text('@${c['profiles']?['username'] ?? 'user'}'))).toList());
      })),
    Padding(padding: const EdgeInsets.all(12), child: Row(children: [
      Expanded(child: TextField(controller: text, decoration: const InputDecoration(hintText: 'Write a comment'))),
      IconButton(icon: const Icon(Icons.send), onPressed: () async {
        if (text.text.trim().isEmpty) return;
        await supabase.from('comments').insert({'post_id': widget.postId, 'user_id': supabase.auth.currentUser!.id, 'body': text.text.trim()});
        text.clear(); if (mounted) setState(() {});
      })
    ]))
  ]));
}
