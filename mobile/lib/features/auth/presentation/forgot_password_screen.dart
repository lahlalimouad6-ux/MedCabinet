import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/form_fields.dart';
import '../data/auth_repository.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;
  String? _sentMessage;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final message = await ref.read(authRepositoryProvider).forgotPassword(_email.text);
      setState(() => _sentMessage = message);
    } on ApiException catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Mot de passe oublié')),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(padding: const EdgeInsets.all(20), children: [
              const Icon(Icons.lock_reset_rounded, size: 72, color: AppColors.primary),
              const SizedBox(height: 16),
              const Text(
                'Indiquez l\'email de votre compte. Vous recevrez un lien de réinitialisation valable 30 minutes.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              AppTextField(controller: _email, label: 'Email', required: true, icon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress, validator: (v) => Validators.email(v)),
              const SizedBox(height: 20),
              LoadingButton(label: 'Envoyer', loading: _loading, onPressed: _submit),
              if (_sentMessage != null) ...[
                const SizedBox(height: 20),
                SectionCard(child: Row(children: [
                  const Icon(Icons.mark_email_read_outlined, color: AppColors.accent),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_sentMessage!)),
                ])),
                const SizedBox(height: 12),
                const InfoBanner(
                  text: 'Ouvrez le lien reçu par email, ou collez le jeton qu\'il contient avec le bouton ci-dessous. '
                      'Pensez à vérifier les courriers indésirables. Sans email reçu, contactez l\'administrateur du cabinet.',
                ),
              ],
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => context.push('/reset-password'),
                icon: const Icon(Icons.key_outlined),
                label: const Text('J\'ai un jeton de réinitialisation'),
              ),
            ]),
          ),
        ),
      );
}

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, this.initialToken});

  final String? initialToken;

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _token = TextEditingController(text: widget.initialToken);
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final message = await ref.read(authRepositoryProvider).resetPassword(_token.text, _password.text);
      if (!mounted) return;
      AppFeedback.success(context, message);
      context.go('/login');
    } on ApiException catch (e) {
      if (mounted) AppFeedback.error(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Nouveau mot de passe')),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(padding: const EdgeInsets.all(20), children: [
              AppTextField(controller: _token, label: 'Jeton de réinitialisation', required: true, icon: Icons.key_outlined,
                  validator: (v) => Validators.required(v, 'Le jeton')),
              formGap,
              AppTextField(controller: _password, label: 'Nouveau mot de passe', required: true, icon: Icons.lock_outline,
                  obscure: true, validator: Validators.password),
              formGap,
              AppTextField(controller: _confirm, label: 'Confirmer', required: true, icon: Icons.lock_outline,
                  obscure: true, validator: Validators.confirm(() => _password.text)),
              const RequiredFieldsNote(),
              const SizedBox(height: 8),
              LoadingButton(label: 'Réinitialiser', loading: _loading, onPressed: _submit),
            ]),
          ),
        ),
      );
}
