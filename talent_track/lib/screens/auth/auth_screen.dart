import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../state/profile_provider.dart';
import '../../models/profile.dart';
import '../onboarding/onboarding_flow.dart';
import '../shell/home_shell.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _page = PageController();
  @override
  void dispose() { _page.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in / Sign up')),
      body: PageView(
        controller: _page,
        children: const [
          _SignInPage(),
          _SignUpPage(),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TextButton(onPressed: ()=> _page.jumpToPage(0), child: const Text('Sign in')),
            TextButton(onPressed: ()=> _page.jumpToPage(1), child: const Text('Sign up')),
          ],
        ),
      ),
    );
  }
}

class _SignInPage extends ConsumerStatefulWidget {
  const _SignInPage();
  @override
  ConsumerState<_SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<_SignInPage> {
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  String? error;

  Future<void> _signIn() async {
    final email = emailCtrl.text.trim();
    final pass = passCtrl.text;
    String? role;
    String name = 'User';
    if (email == 'athlete@demo.com' && pass == '123456') { role = 'athlete'; name = 'Athlete'; }
    if (email == 'coach@demo.com' && pass == '123456') { role = 'coach'; name = 'Coach'; }
    if (email == 'sai@demo.com' && pass == '123456') { role = 'sai'; name = 'SAI Admin'; }
    if (role == null) {
      setState(()=> error = 'Invalid credentials (try athlete@demo.com / coach@demo.com / sai@demo.com with password 123456)');
      return;
    }
    // Seed minimal profile
    ref.read(profileProvider.notifier).set(
      UserProfile(role: role, name: name, goals: const [], activityLevel: 'beginner')
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('loggedIn', true);
    final onboarded = prefs.getBool('onboarded') ?? false;
    if (!mounted) return;
    if (onboarded) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));
    } else {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const OnboardingFlow()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Welcome back 👋', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
          TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Password'), obscureText: true),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _signIn, child: const Text('Sign in')),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(onPressed: (){}, icon: const Icon(Icons.g_mobiledata), label: const Text('Continue with Google (placeholder)')),
          ),
          const Spacer(),
          const Text('Demo credentials:', style: TextStyle(fontWeight: FontWeight.w600)),
          const Text('• athlete@demo.com / 123456'),
          const Text('• coach@demo.com / 123456'),
          const Text('• sai@demo.com / 123456'),
          if (error != null) Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(error!, style: const TextStyle(color: Colors.red)),
          )
        ],
      ),
    );
  }
}

class _SignUpPage extends ConsumerStatefulWidget {
  const _SignUpPage();
  @override
  ConsumerState<_SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<_SignUpPage> {
  String role = 'athlete';
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final mobileCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  Future<void> _signUp() async {
    // UI-only: set basic profile and go to onboarding
    ref.read(profileProvider.notifier).set(
      UserProfile(role: role, name: nameCtrl.text.trim().isEmpty ? 'Athlete' : nameCtrl.text.trim(), goals: const [], activityLevel: 'beginner')
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('loggedIn', true);
    await prefs.setBool('onboarded', false);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const OnboardingFlow()));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Create account', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          const Text('Choose your role'),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(label: const Text('Athlete'), selected: role=='athlete', onSelected: (_)=> setState(()=> role='athlete')),
              ChoiceChip(label: const Text('Coach'), selected: role=='coach', onSelected: (_)=> setState(()=> role='coach')),
              ChoiceChip(label: const Text('SAI Admin'), selected: role=='sai', onSelected: (_)=> setState(()=> role='sai')),
            ],
          ),
          const SizedBox(height: 12),
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
          TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
          TextField(controller: mobileCtrl, decoration: const InputDecoration(labelText: 'Mobile number'), keyboardType: TextInputType.phone),
          TextField(controller: passCtrl, decoration: const InputDecoration(labelText: 'Password'), obscureText: true),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _signUp, child: const Text('Sign up')),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(onPressed: (){}, icon: const Icon(Icons.g_mobiledata), label: const Text('Continue with Google (placeholder)')),
          ),
          const Spacer(),
          const Text('Demo roles also available during sign-in.', style: TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }
}

