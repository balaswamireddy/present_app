import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  final _supabase = Supabase.instance.client;

  Future<void> _register() async {
    if (_formKey.currentState!.validate()) {
      if (_passwordController.text != _confirmPasswordController.text) {
        _showError('Passwords do not match');
        return;
      }

      setState(() {
        _isLoading = true;
      });

      try {
        // Sign up the user
        final response = await _supabase.auth.signUp(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );

        if (response.user != null) {
          if (response.user!.emailConfirmedAt != null) {
            // User is already confirmed (email confirmation disabled)
            await _createUserProfile(response.user!);
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/home');
            }
          } else {
            // Email confirmation required - show message
            _showMessage(
              'Registration successful! Please check your email for confirmation link.',
            );
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/login');
            }
          }
        } else if (response.session != null) {
          // User is automatically signed in (email confirmation disabled)
          await _createUserProfile(response.session!.user);
          if (mounted) {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        }
      } on AuthException catch (authError) {
        // Handle specific auth errors
        if (authError.message.contains('confirmation') ||
            authError.message.contains('email') ||
            authError.message.contains('unexpected_failure')) {
          _showMessage(
            'Account created! If email confirmation is required, please check your email.',
          );
          if (mounted) {
            Navigator.of(context).pushReplacementNamed('/login');
          }
        } else {
          _showError('Registration failed: ${authError.message}');
        }
      } catch (e) {
        // Handle the specific "Error sending confirmation email" error
        if (e.toString().contains('confirmation email') ||
            e.toString().contains('unexpected_failure') ||
            e.toString().contains('500')) {
          _showMessage(
            'Account might be created! The system had trouble sending confirmation email. Try logging in or contact support.',
          );
          if (mounted) {
            Navigator.of(context).pushReplacementNamed('/login');
          }
        } else {
          _showError('Registration failed: ${e.toString()}');
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  Future<void> _createUserProfile(User user) async {
    try {
      // Check if user profile already exists
      final existingProfile = await _supabase
          .from('user_profiles')
          .select('id')
          .eq('id', user.id)
          .maybeSingle();

      if (existingProfile == null) {
        // Create user profile if it doesn't exist - only required fields for streamlined schema
        await _supabase.from('user_profiles').insert({
          'id': user.id,
          'username': user.email?.split('@')[0] ?? 'user',
          'email': user.email ?? '',
          'location': '',
        });

        print('✅ User profile created successfully for: ${user.email}');
      } else {
        print('✅ User profile already exists for: ${user.email}');
      }
    } catch (e) {
      // Show the actual error instead of hiding it
      print('❌ Error creating user profile: $e');
      _showError('Profile creation failed: ${e.toString()}');
      rethrow; // Re-throw to prevent silent failures
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your email';
                  }
                  if (!value.contains('@')) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a password';
                  }
                  if (value.length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _confirmPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm Password',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please confirm your password';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _register,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator()
                    : const Text('Register'),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pushReplacementNamed('/login');
                },
                child: const Text('Already have an account? Login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
