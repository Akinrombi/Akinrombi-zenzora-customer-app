import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../services/customer_data_service.dart';
import '../../services/google_auth_service.dart';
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
  bool _signIn = true, _busy = false, _hidePassword = true;

  @override
  void dispose() {
    _name.dispose(); _phone.dispose(); _email.dispose(); _password.dispose();
    super.dispose();
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _googleSignIn() async {
    setState(() => _busy = true);
    try {
      await GoogleAuthService.signIn();
      if (mounted && SupabaseService.currentUser != null) context.go('/');
    } on AuthException catch (e) {
      _message(e.message);
    } catch (e) {
      debugPrint('Google sign-in failed: $e');
      _message('Google sign-in failed. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final client = SupabaseService.client;
    if (client == null) { _message('Supabase is not configured yet.'); return; }
    setState(() => _busy = true);
    try {
      if (_signIn) {
        final result = await client.auth.signInWithPassword(email: _email.text.trim(), password: _password.text);
        final user = result.user;
        if (user == null) throw AuthException('Sign-in did not return a user.');
        await CustomerDataService.saveCustomerProfile(user);
        if (mounted) context.go('/');
      } else {
        final result = await client.auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          data: {'role':'customer','name':_name.text.trim(),'full_name':_name.text.trim(),'phone':_phone.text.trim()},
        );
        final user = result.user;
        if (user == null) throw AuthException('Account could not be created.');
        if (result.session != null) {
          await CustomerDataService.saveCustomerProfile(user, fullName: _name.text.trim(), phone: _phone.text.trim());
          if (mounted) context.go('/');
        } else {
          _message('Account created. Check your email to confirm, then sign in.');
          if (mounted) setState(() => _signIn = true);
        }
      }
    } on AuthException catch (e) {
      _message(e.message);
    } catch (e) {
      debugPrint('Email authentication failed: $e');
      _message('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Form(
        key: _formKey,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(height:72,width:72,alignment:Alignment.center,decoration:const BoxDecoration(color:AppColors.green,shape:BoxShape.circle),child:const Text('Z',style:TextStyle(color:Colors.white,fontSize:42,fontWeight:FontWeight.w900))),
          const SizedBox(height:24),
          Text(_signIn ? 'Welcome back' : 'Create your Zenzora account',textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.w800)),
          const SizedBox(height:8),
          Text(_signIn ? 'Your food don land.' : 'Food, groceries and rides — all in one place.',textAlign:TextAlign.center,style:const TextStyle(color:AppColors.muted)),
          const SizedBox(height:24),
          OutlinedButton.icon(
            onPressed: _busy ? null : _googleSignIn,
            icon: const Icon(Icons.g_mobiledata, size: 30, color: Colors.black),
            label: const Text('Continue with Google', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700)),
            style: OutlinedButton.styleFrom(backgroundColor: Colors.white, minimumSize: const Size.fromHeight(52), side: const BorderSide(color: Color(0xFFE0E0E0))),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Row(children: [
              Expanded(child: Divider()),
              Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('or continue with email')),
              Expanded(child: Divider()),
            ]),
          ),
          if (!_signIn) ...[
            TextFormField(controller:_name,textCapitalization:TextCapitalization.words,decoration:const InputDecoration(labelText:'Full name',prefixIcon:Icon(Icons.person_outline)),validator:(v)=>!_signIn && (v==null || v.trim().isEmpty)?'Enter your name':null),
            const SizedBox(height:14),
            TextFormField(controller:_phone,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'Phone number',prefixIcon:Icon(Icons.phone_outlined)),validator:(v)=>!_signIn && (v==null || v.trim().isEmpty)?'Enter your phone number':null),
            const SizedBox(height:14),
          ],
          TextFormField(controller:_email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Email address',prefixIcon:Icon(Icons.email_outlined)),validator:(v)=>v==null || !v.contains('@')?'Enter a valid email':null),
          const SizedBox(height:14),
          TextFormField(controller:_password,obscureText:_hidePassword,decoration:InputDecoration(labelText:'Password',prefixIcon:const Icon(Icons.lock_outline),suffixIcon:IconButton(onPressed:()=>setState(()=>_hidePassword=!_hidePassword),icon:Icon(_hidePassword?Icons.visibility_outlined:Icons.visibility_off_outlined))),validator:(v)=>v==null || v.length<6?'Use at least 6 characters':null),
          const SizedBox(height:22),
          FilledButton(onPressed:_busy?null:_submit,style:FilledButton.styleFrom(backgroundColor:AppColors.green,minimumSize:const Size.fromHeight(54)),child:_busy?const SizedBox(height:22,width:22,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):Text(_signIn?'Sign in':'Create account')),
          TextButton(onPressed:_busy?null:()=>setState(()=>_signIn=!_signIn),child:Text(_signIn?'New to Zenzora? Create an account':'Already have an account? Sign in')),
          const Text('Secure customer sign-in powered by Supabase.',textAlign:TextAlign.center,style:TextStyle(color:AppColors.muted,fontSize:12)),
        ]),
      )),
    ))),
  );
}
