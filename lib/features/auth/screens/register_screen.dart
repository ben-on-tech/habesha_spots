import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/supabase_client.dart';
import 'package:flutter/foundation.dart';
import '../../../core/utils/error_messages.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name  = TextEditingController();
  final _email = TextEditingController();
  final _pass  = TextEditingController();
  bool _loading = false, _obscure = true;

  Future<void> _register() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter your name')));
      return;
    }
    setState(() => _loading = true);
    try {
      final res = await supabase.auth.signUp(
        email: _email.text.trim(),
        password: _pass.text,
        data: {'full_name': _name.text.trim()},
      );
      if (!mounted) return;
      // With email confirmation enabled, signUp returns no session — send the
      // user to verify their email first. Otherwise they're already signed in.
      if (res.session == null) {
        context.push('/auth/verify?email=${Uri.encodeComponent(_email.text.trim())}');
      } else {
        context.pushReplacement('/auth/role');
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _googleSignIn() async {
  setState(() => _loading = true);
  try {
    const clientId = '21370612368-n2rt1igi8aksbrcjcs9tv258vnuri0tn.apps.googleusercontent.com';
    final GoogleSignIn googleSignIn = kIsWeb
      ? GoogleSignIn(clientId: clientId)
      : GoogleSignIn(serverClientId: clientId);
    final googleUser = await googleSignIn.signIn();
    if (googleUser == null) { setState(() => _loading = false); return; }
    final googleAuth = await googleUser.authentication;
    final accessToken = googleAuth.accessToken;
    final idToken = googleAuth.idToken;
    if (idToken == null) throw 'idToken is null';
    if (accessToken == null) throw 'accessToken is null';
    await supabase.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );
    if (mounted) {
  // Check if this is a new user by checking if they have a role set
  final uid = supabase.auth.currentUser?.id;
  if (uid != null) {
    await supabase
        .from('profiles')
        .select('role')
        .eq('id', uid)
        .single();
    // If role is still default 'user' and display_name suggests new signup
    // check if profile was just created (within last 10 seconds)
    final createdAt = await supabase
        .from('profiles')
        .select('created_at')
        .eq('id', uid)
        .single();
    final created = DateTime.parse(createdAt['created_at']);
    final isNew = DateTime.now().difference(created).inSeconds < 30;
    if (!mounted) return;
    if (isNew) {
      context.go('/auth/role');
    } else {
      context.go('/');
    }
  }
}
  } catch (e) {
    debugPrint('GOOGLE ERROR: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(friendlyError(e, fallback: 'Sign-up failed. Please try again.')), backgroundColor: Colors.red));
    }
  } finally {
    if (mounted) setState(() => _loading = false);
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Account'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const SizedBox(height: 24),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset('assets/icon/icon.png', width: 56, height: 56, fit: BoxFit.cover)),
            const SizedBox(height: 24),
            TextFormField(controller: _name,
              decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person_outline))),
            const SizedBox(height: 16),
            TextFormField(controller: _email, keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined))),
            const SizedBox(height: 16),
            TextFormField(controller: _pass, obscureText: _obscure,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure)))),
            const SizedBox(height: 24),

            // Email register button
            ElevatedButton(
              onPressed: _loading ? null : _register,
              child: _loading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Create Account'),
            ),
            const SizedBox(height: 16),

            // Divider
            Row(children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('or', style: TextStyle(color: Colors.grey.shade500))),
              const Expanded(child: Divider()),
            ]),
            const SizedBox(height: 16),

            // Google sign up
            OutlinedButton(
              onPressed: _loading ? null : _googleSignIn,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                side: BorderSide(color: Colors.grey.shade300)),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
  width: 20, height: 20,
  decoration: const BoxDecoration(
    shape: BoxShape.circle,
    color: Colors.white,
  ),
  child: const Center(
    child: Text('G', style: TextStyle(
      color: Colors.red,
      fontWeight: FontWeight.w800,
      fontSize: 14,
    )),
  ),
),
                const SizedBox(width: 12),
                const Text('Sign up with Google', style: TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(height: 16),

            // Phone sign up
            /*OutlinedButton(
              onPressed: () => context.push('/auth/phone'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                side: BorderSide(color: Colors.grey.shade300)),
              child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.phone_outlined),
                SizedBox(width: 12),
                Text('Sign up with Phone', style: TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),*/
            const SizedBox(height: 16),

            TextButton(
              onPressed: () => context.pop(),
              child: const Text('Already have an account? Sign In')),
          ]),
        ),
      ),
    );
  }
}