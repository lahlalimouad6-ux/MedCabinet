import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/form_fields.dart';
import '../application/auth_controller.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  /// Comptes de démonstration FICTIFS (profil dev du backend), affichés en mode debug uniquement.
  static const _demoAccounts = [
    ('Secrétaire', 'secretaire@demo.medicabinet.ma'),
    ('Médecin', 'dr.alaoui@demo.medicabinet.ma'),
    ('Patient', 'patient@demo.medicabinet.ma'),
  ];

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).login(_email.text, _password.text);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final sessionMessage = auth is AuthUnauthenticated ? auth.message : null;
    return Scaffold(
      backgroundColor: AppColors.secondary,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const AppLogo(size: 72),
                    const SizedBox(height: 8),
                    const Text('Connectez-vous à votre espace', textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 32),
                    if (_error != null || sessionMessage != null) ...[
                      _MessageBox(text: _error ?? sessionMessage!, isError: _error != null),
                      const SizedBox(height: 16),
                    ],
                    AppTextField(
                      key: const Key('login-email'),
                      controller: _email,
                      label: 'Email',
                      required: true,
                      icon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      validator: (v) => Validators.email(v),
                    ),
                    formGap,
                    AppTextField(
                      key: const Key('login-password'),
                      controller: _password,
                      label: 'Mot de passe',
                      required: true,
                      icon: Icons.lock_outline,
                      obscure: _obscure,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _submit(),
                      validator: (v) => Validators.required(v, 'Le mot de passe'),
                      suffix: IconButton(
                        tooltip: _obscure ? 'Afficher' : 'Masquer',
                        icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(onPressed: () => context.push('/forgot-password'), child: const Text('Mot de passe oublié ?')),
                    ),
                    const SizedBox(height: 8),
                    LoadingButton(key: const Key('login-submit'), label: 'Se connecter', loading: _loading, onPressed: _submit),
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('Nouveau patient ?'),
                        TextButton(onPressed: () => context.push('/register'), child: const Text('Créer un compte')),
                      ],
                    ),
                    if (kDebugMode) ...[
                      const SizedBox(height: 16),
                      const DemoBanner(text: 'Mode démonstration : comptes FICTIFS du jeu de données de test '
                          '(mot de passe Demo@2026). Touchez un compte pour remplir le formulaire.'),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                        for (final (label, email) in _demoAccounts)
                          ActionChip(
                            label: Text(label),
                            onPressed: () => setState(() {
                              _email.text = email;
                              _password.text = 'Demo@2026';
                            }),
                          ),
                      ]),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.text, required this.isError});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.danger : AppColors.warning;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(children: [
        Icon(isError ? Icons.error_outline : Icons.info_outline, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(text, key: const Key('login-error'))),
      ]),
    );
  }
}
