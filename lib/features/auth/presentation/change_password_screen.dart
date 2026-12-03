import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/form_widgets.dart';
import '../application/auth_controller.dart';
import '../../../core/theme/neumorphism.dart';

/// Cambio de contraseña obligatorio (alta o restablecimiento): `PUT /contrasena`.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _saving = false;
  bool _obscure = true;
  Map<String, List<String>> _serverErrors = const {};
  String? _generalError;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _serverErrors = const {};
      _generalError = null;
    });
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      await ref.read(authControllerProvider.notifier).changePassword(
            current: _currentCtrl.text,
            password: _newCtrl.text,
            confirmation: _confirmCtrl.text,
          );
      // El router lleva a la siguiente pantalla al cambiar el estado.
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _serverErrors = e.fieldErrors;
        if (e.fieldErrors.isEmpty) _generalError = e.message;
      });
      _formKey.currentState!.validate();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _server(String field) => _serverErrors[field]?.join('\n');

  InputDecoration _decoration(String hint) => InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          tooltip: _obscure ? 'Mostrar contraseñas' : 'Ocultar contraseñas',
          icon: Icon(
            _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Elige tu contraseña'),
        automaticallyImplyLeading: false,
        actions: [
          TextButton(
            onPressed: () => ref.read(authControllerProvider.notifier).signOut(),
            child: const Text('Salir'),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text(
                'Por seguridad, cambia la contraseña temporal que te dieron por '
                'una que solo tú conozcas.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const FieldLabel('Contraseña actual (temporal)'),
              TextFormField(
                controller: _currentCtrl,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.password],
                decoration: _decoration('Contraseña actual'),
                validator: (v) => (v == null || v.isEmpty)
                    ? 'Ingresa tu contraseña actual'
                    : _server('password_actual'),
              ),
              const FieldLabel('Nueva contraseña'),
              TextFormField(
                controller: _newCtrl,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.newPassword],
                decoration: _decoration('Mínimo 8 caracteres'),
                validator: (v) {
                  if (v == null || v.length < 8) return 'Mínimo 8 caracteres';
                  if (v == _currentCtrl.text) {
                    return 'Elige una contraseña distinta de la actual.';
                  }
                  return _server('password');
                },
              ),
              const FieldLabel('Confirma la nueva contraseña'),
              TextFormField(
                controller: _confirmCtrl,
                obscureText: _obscure,
                decoration: _decoration('Repite la contraseña'),
                validator: (v) =>
                    v != _newCtrl.text ? 'Las contraseñas no coinciden' : null,
              ),
              if (_generalError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _generalError!,
                  style: TextStyle(color: AppColors.danger),
                ),
              ],
              const SizedBox(height: 24),
              NeuFilledButton(
                onPressed: _saving ? null : _submit,
                child: Text(_saving ? 'Guardando…' : 'Guardar contraseña'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
