import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/supabase_client.dart';
import 'package:flutter/foundation.dart';
import '../../../core/utils/error_messages.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email  = TextEditingController();
  final _pass   = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  Future<void> _login() async {
    setState(() => _loading = true);
    try {
      await supabase.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _pass.text);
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
    } on AuthException catch (e) {
      // Unconfirmed email: send them to the verify screen instead of erroring.
      if (e.code == 'email_not_confirmed' ||
          e.message.toLowerCase().contains('not confirmed')) {
        if (mounted) {
          context.push('/auth/verify?email=${Uri.encodeComponent(_email.text.trim())}');
        }
        return;
      }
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
      SnackBar(content: Text(friendlyError(e, fallback: 'Sign-in failed. Please try again.')), backgroundColor: Colors.red));
    }
  } finally {
    if (mounted) setState(() => _loading = false);
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        // Let guests dismiss the sign-in screen and return to browsing.
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 48),
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset('assets/icon/icon.png', width: 56, height: 56, fit: BoxFit.cover))),
            const SizedBox(height: 24),
            Center(
              child: Text('Welcome back',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800))),
            const SizedBox(height: 8),
            Center(
              child: Text('Sign in to discover spots & events',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey))),
            const SizedBox(height: 40),

            // Email field
            TextFormField(controller: _email, keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.email_outlined))),
            const SizedBox(height: 16),

            // Password field
            TextFormField(controller: _pass, obscureText: _obscure,
              decoration: InputDecoration(labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _obscure = !_obscure)))),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.push('/auth/forgot'),
                child: const Text('Forgot password?'),
              ),
            ),
            const SizedBox(height: 8),

            // Sign in button
            ElevatedButton(
              onPressed: _loading ? null : _login,
              child: _loading
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Sign In'),
            ),
            const SizedBox(height: 16),

            // Divider
            Row(children: [
              const Expanded(child: Divider()),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('or', style: TextStyle(color: Colors.grey.shade500))),
              const Expanded(child: Divider()),
            ]),
            const SizedBox(height: 16),

            // Google sign in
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
                const Text('Continue with Google', style: TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(height: 16),

            // Phone sign in
            /*OutlinedButton(
              onPressed: () => context.push('/auth/phone'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                side: BorderSide(color: Colors.grey.shade300)),
              child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.phone_outlined),
                SizedBox(width: 12),
                Text('Continue with Phone', style: TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),*/
            const SizedBox(height: 16),

            Center(child: TextButton(
              onPressed: () => context.push('/auth/register'),
              child: const Text("Don't have an account? Sign Up"),
            )),
          ]),
        ),
      ),
    );
  }
}