import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';
import '../../services/supabase_service.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isSignIn = true;
  bool _loading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final client = SupabaseService.client;
    if (client == null) {
      _showMessage('Connect Supabase to enable customer accounts.');
      return;
    }

    setState(() => _loading = true);
    try {
      if (_isSignIn) {
        final response = await client.auth.signInWithPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
        final user = response.user;
        if (user == null) throw const AuthException('Sign-in did not return a user.');
        await CustomerDataService.saveCustomerProfile(
          user,
          fullName: _name.text.trim().isEmpty ? null : _name.text.trim(),
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
        );
        if (mounted) context.go('/');
      } else {
        final response = await client.auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          data: {
            'role': 'customer',
            'name': _name.text.trim(),
            'full_name': _name.text.trim(),
            'phone': _phone.text.trim(),
          },
        );
        final user = response.user;
        if (user == null) throw const AuthException('Account could not be created.');
        if (response.session != null) {
          await CustomerDataService.saveCustomerProfile(
            user,
            fullName: _name.text.trim(),
            phone: _phone.text.trim(),
          );
          if (mounted) context.go('/');
        } else {
          _showMessage('Account created. Check your email to confirm, then sign in.');
          if (mounted) setState(() => _isSignIn = true);
        }
      }
    } on AuthException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      _showMessage('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.green,
                        shape: BoxShape.circle,
                      ),
                      child: const Text('Z', style: TextStyle(
                        color: Colors.white, fontSize: 42, fontWeight: FontWeight.w900,
                      )),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      _isSignIn ? 'Welcome back' : 'Create your Zenzora account',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isSignIn ? 'Sign in and let’s get things moving.' : 'Good food, everyday essentials and rides — all in one place.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 28),
                    if (!_isSignIn) ...[
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline)),
                        validator: (value) => !_isSignIn && (value == null || value.trim().isEmpty) ? 'Enter your name' : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Phone number', prefixIcon: Icon(Icons.phone_outlined), hintText: '+234...'),
                        validator: (value) => !_isSignIn && (value == null || value.trim().isEmpty) ? 'Enter your phone number' : null,
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.email_outlined)),
                      validator: (value) {
                        if (value == null || !value.contains('@')) return 'Enter a valid email address';
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        ),
                      ),
                      validator: (value) => value == null || value.length < 6 ? 'Use at least 6 characters' : null,
                    ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.green,
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: _loading
                          ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_isSignIn ? 'Sign in' : 'Create account', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: _loading ? null : () => setState(() => _isSignIn = !_isSignIn),
                      child: Text(_isSignIn ? 'New to Zenzora? Create an account' : 'Already have an account? Sign in'),
                    ),
                    const SizedBox(height: 10),
                    const Text('Secure customer sign-in powered by Supabase.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
