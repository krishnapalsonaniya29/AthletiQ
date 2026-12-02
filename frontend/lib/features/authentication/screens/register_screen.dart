// AthletIQ - Registration Screen
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../providers.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final success = await auth.register(
        _nameController.text.trim(),
        _emailController.text.trim(),
        _passwordController.text,
        _confirmPasswordController.text);
    if (success && mounted) {
      Navigator.pushReplacementNamed(context, AppConstants.dashboardRoute);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 32),
                Center(
                    child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                            color: AppTheme.lightBlue,
                            borderRadius: BorderRadius.circular(20)),
                        child: const Icon(Icons.fitness_center,
                            size: 40, color: AppTheme.primaryBlue))),
                const SizedBox(height: 16),
                const Center(
                    child: Text('Create Account',
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryText))),
                const SizedBox(height: 8),
                const Center(
                    child: Text('Join AthletIQ today',
                        style: TextStyle(color: AppTheme.secondaryText))),
                const SizedBox(height: 32),
                Consumer<AuthProvider>(builder: (_, auth, _) {
                  if (auth.errorMessage != null) {
                    return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                                color:
                                    AppTheme.errorColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8)),
                            child: Text(auth.errorMessage!,
                                style: const TextStyle(
                                    color: AppTheme.errorColor,
                                    fontSize: 13))));
                  }
                  return const SizedBox.shrink();
                }),
                TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: Icon(Icons.person_outlined)),
                    validator: (v) => v == null || v.length < 2
                        ? 'Name must be at least 2 characters'
                        : null),
                const SizedBox(height: 16),
                TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                        labelText: 'Email Address',
                        prefixIcon: Icon(Icons.email_outlined)),
                    validator: (v) => v == null || !v.contains('@')
                        ? 'Enter a valid email'
                        : null),
                const SizedBox(height: 16),
                TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outlined),
                        suffixIcon: IconButton(
                            icon: Icon(_obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword))),
                    validator: (v) {
                      if (v == null || v.length < 8) {
                        return 'Password must be at least 8 characters';
                      }
                      if (!RegExp(r'[A-Z]').hasMatch(v)) {
                        return 'Must contain an uppercase letter';
                      }
                      if (!RegExp(r'[a-z]').hasMatch(v)) {
                        return 'Must contain a lowercase letter';
                      }
                      if (!RegExp(r'[0-9]').hasMatch(v)) {
                        return 'Must contain a digit';
                      }
                      return null;
                    }),
                const SizedBox(height: 16),
                TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirmPassword,
                    decoration: InputDecoration(
                        labelText: 'Confirm Password',
                        prefixIcon: const Icon(Icons.lock_outlined),
                        suffixIcon: IconButton(
                            icon: Icon(_obscureConfirmPassword
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () => setState(() =>
                                _obscureConfirmPassword =
                                    !_obscureConfirmPassword))),
                    validator: (v) => v != _passwordController.text
                        ? 'Passwords do not match'
                        : null),
                const SizedBox(height: 24),
                Consumer<AuthProvider>(
                    builder: (_, auth, _) => CustomButton(
                        label: 'Create Account',
                        isLoading: auth.isLoading,
                        onPressed: _register)),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('Already have an account? ',
                      style: TextStyle(color: AppTheme.secondaryText)),
                  TextButton(
                      onPressed: () => Navigator.pushReplacementNamed(
                          context, AppConstants.loginRoute),
                      child: const Text('Login')),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
