import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RegisterScreenSimple extends StatefulWidget {
  const RegisterScreenSimple({super.key});

  @override
  State<RegisterScreenSimple> createState() => _RegisterScreenSimpleState();
}

class _RegisterScreenSimpleState extends State<RegisterScreenSimple> {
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
        // Direct approach - create user profile manually
        final email = _emailController.text.trim();
        final password = _passwordController.text;

        // Try to sign up - this will work if email confirmation is disabled
        final response = await _supabase.auth.signUp(
          email: email,
          password: password,
        );

        if (response.user != null) {
          // Check if user is immediately available (no email confirmation)
          if (response.session != null) {
            // User is signed in immediately
            await _createUserProfile(response.user!);
            if (mounted) {
              _showMessage('Registration successful!');
              Navigator.of(context).pushReplacementNamed('/home');
            }
          } else {
            // Email confirmation might be required
            _showMessage(
              'Registration initiated. If email confirmation is enabled, check your email.',
            );
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/login');
            }
          }
        }
      } on AuthException catch (e) {
        if (e.message.contains('confirmation') || e.message.contains('email')) {
          _showMessage(
            'Registration successful! Check your email if confirmation is required.',
          );
          if (mounted) {
            Navigator.of(context).pushReplacementNamed('/login');
          }
        } else {
          _showError('Registration failed: ${e.message}');
        }
      } catch (e) {
        _showError('Registration failed: ${e.toString()}');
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
      final existingProfile = await _supabase
          .from('user_profiles')
          .select('id')
          .eq('id', user.id)
          .maybeSingle();

      if (existingProfile == null) {
        await _supabase.from('user_profiles').insert({
          'id': user.id,
          'username': user.email?.split('@')[0] ?? 'user',
          'email': user.email ?? '',
          'location': '',
        });
        print('✅ User profile created successfully for: ${user.email}');
      }
    } catch (e) {
      print('❌ Error creating user profile: $e');
      // Don't throw - allow registration to continue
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
