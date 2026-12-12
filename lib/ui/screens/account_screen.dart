import 'package:flutter/material.dart';
import '../../core/design.dart';
import '../../services/cloud_service.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, this.recoverySession = false});
  final bool recoverySession;
  @override State<AccountScreen> createState() => _AccountScreenState();
}
class _AccountScreenState extends State<AccountScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _agree = false;
  bool _showPassword = false;
  bool _create = false, _recover = false, _busy = false, _sent = false;
  String? _message;
  @override void initState() {
    super.initState();
    CloudService.instance.addListener(_accountChanged);
  }
  void _accountChanged() {
    if (mounted && CloudService.instance.authError != null) {
      setState(() => _message = CloudService.instance.authError);
    }
    if (mounted && !_busy && CloudService.instance.signedIn && !widget.recoverySession) {
      Navigator.maybePop(context);
    }
  }
  Future<void> _google() async {
    setState(() { _busy = true; _message = null; });
    try {
      await CloudService.instance.continueWithGoogle();
      if (mounted) setState(() => _message = 'Continue in your browser. You can return here to use email instead.');
    } catch (e) { if (mounted) setState(() => _message = '$e'); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  @override void dispose() { CloudService.instance.removeListener(_accountChanged); _email.dispose(); _password.dispose(); _code.dispose(); super.dispose(); }
  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_create && !_recover && !widget.recoverySession && !_agree) { setState(() => _message='Please read and accept the pilot notice.'); return; }
    setState(() { _busy = true; _message = null; });
    try {
      final cloud = CloudService.instance;
      String message;
      if (widget.recoverySession) {
        await cloud.updateRecoveredPassword(_password.text);
        message = 'Password updated.';
      } else if (_recover && !_sent) {
        await cloud.requestRecovery(_email.text);
        _sent = true;
        message = 'Recovery email requested. Enter its one-time code, or copy the recovery link from the email and paste it below without opening it. Never share it.';
      } else if (_recover) {
        await cloud.confirmRecovery(_email.text, _code.text, _password.text);
        message = 'Password updated. You are signed in.';
      } else {
        message = await cloud.authenticate(_email.text, _password.text, create: _create);
      }
      if (mounted) setState(() => _message = message);
      if (mounted && cloud.signedIn) Navigator.pop(context);
    } catch (e) { if (mounted) setState(() => _message = e.toString()); }
    finally { if (mounted) setState(() => _busy = false); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Your account')),
    body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560),child: ListView(
      padding: const EdgeInsets.all(24),children: [
        PageIntro(eyebrow: 'Terrastep / Private by default',title: (_recover || widget.recoverySession) ? 'Reset password' : _create ? 'Create account' : 'Sign in',
          subtitle: 'Private activity backup. Optional local competition.'),
        if (!_recover && !widget.recoverySession) ...[
          OutlinedButton(onPressed: _busy ? null : _google, child: const Text('Continue with Google')),
          const Padding(padding: EdgeInsets.symmetric(vertical: 16),child: Center(child: Text('or use email'))),
        ],
        GlassPanel(child: Form(key: _form,child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,children: [
          if (!widget.recoverySession) TextFormField(controller: _email,keyboardType: TextInputType.emailAddress,autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email'),validator: (s) => s != null && RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(s.trim()) ? null : 'Enter a valid email'),
          const SizedBox(height: 16),
          if (widget.recoverySession || !_recover || _sent) ...[
            if (_recover) ...[
              TextFormField(controller: _code,decoration: const InputDecoration(labelText: 'Recovery code or copied link'),validator: (s) => s == null || s.trim().isEmpty ? 'Enter the recovery code' : null),
              const SizedBox(height: 16),
            ],
            TextFormField(controller: _password,obscureText: !_showPassword,autofillHints: [_create || _recover ? AutofillHints.newPassword : AutofillHints.password],
              decoration: InputDecoration(labelText: (_recover || widget.recoverySession) ? 'New password' : 'Password', suffixIcon: IconButton(tooltip: _showPassword ? 'Hide password' : 'Show password', onPressed: () => setState(() => _showPassword = !_showPassword), icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined))),
              validator: (s) => s == null || s.length < 8 ? 'Use at least 8 characters' : null),
            const SizedBox(height: 16),
          ],
          if (_create && !_recover) CheckboxListTile(contentPadding:EdgeInsets.zero,value:_agree,onChanged:_busy?null:(v)=>setState(()=>_agree=v??false),title:const Text('I understand the pilot privacy & safety notice'),subtitle:const Text('Fitness is private by default. Competition is optional and adult-only. Public results are delayed, not anonymous. Territory gives no rights to land. Walk only where safe and permitted. Account deletion is available in Settings.')),
          if (_message != null) Padding(padding: const EdgeInsets.only(bottom: 16),child: Text(_message!,semanticsLabel: _message)),
          FilledButton(onPressed: _busy ? null : _submit,child: Text(_busy ? 'Please wait…' : widget.recoverySession ? 'Set new password' : _recover ? (_sent ? 'Reset password' : 'Send recovery email') : _create ? 'Create account' : 'Sign in')),
          if (!widget.recoverySession) TextButton(onPressed: _busy ? null : () => setState(() { _recover = false; _create = !_create; _message = null; }),child: Text(_create ? 'Already have an account? Sign in' : 'New here? Create an account')),
          if (!widget.recoverySession) TextButton(onPressed: _busy ? null : () => setState(() { _recover = !_recover; _sent = false; _message = null; }),child: Text(_recover ? 'Back to sign in' : 'Forgot password?')),
        ]))),
        const SizedBox(height: 20),
        const Text('Cloud sync stores activity totals privately. Competition is an adult pilot, not proof of ownership of real land. Never enter unsafe or restricted areas to play.'),
      ],
    ))),
  );
}
