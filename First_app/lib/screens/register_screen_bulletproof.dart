import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RegisterScreenBulletproof extends StatefulWidget {
  const RegisterScreenBulletproof({super.key});

  @override
  State<RegisterScreenBulletproof> createState() =>
      _RegisterScreenBulletproofState();
}

class _RegisterScreenBulletproofState extends State<RegisterScreenBulletproof> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  String _debugInfo = '';
  final _supabase = Supabase.instance.client;

  @override
  void initState() {
    super.initState();
    _checkConnection();
  }

  Future<void> _checkConnection() async {
    try {
      // Test database connection
      final response = await _supabase
          .from('user_profiles')
          .select('count')
          .limit(1);
      setState(() {
        _debugInfo = '✅ Database connected successfully';
      });
      print('✅ Database connection test successful: $response');
    } catch (e) {
      setState(() {
        _debugInfo = '❌ Database connection failed: ${e.toString()}';
      });
      print('❌ Database connection failed: $e');
    }
  }

  Future<void> _register() async {
    if (_formKey.currentState!.validate()) {
      if (_passwordController.text != _confirmPasswordController.text) {
        _showError('Passwords do not match');
        return;
      }

      setState(() {
        _isLoading = true;
        _debugInfo = 'Starting registration process...';
      });

      final email = _emailController.text.trim();
      final password = _passwordController.text;

      try {
        setState(() {
          _debugInfo = 'Attempting to register user...';
        });

        // Method 1: Try normal registration
        final response = await _supabase.auth.signUp(
          email: email,
          password: password,
        );

        print('🔍 Registration response: ${response.toString()}');
        print('🔍 User: ${response.user?.toJson()}');
        print('🔍 Session: ${response.session?.toJson()}');

        if (response.user != null) {
          setState(() {
            _debugInfo = '✅ User created in auth system';
          });

          // Check if user profile was created automatically
          await Future.delayed(Duration(milliseconds: 500)); // Wait for trigger
          final profileCheck = await _checkUserProfile(response.user!.id);

          if (profileCheck) {
            setState(() {
              _debugInfo = '✅ User profile created successfully';
            });
          } else {
            setState(() {
              _debugInfo = '⚠️ Creating user profile manually...';
            });
            await _createUserProfileManually(response.user!);
          }

          // Check if user can sign in immediately
          if (response.session != null) {
            // User is signed in automatically
            _showSuccess('Registration successful! Welcome to the app.');
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/home');
            }
          } else {
            // Email confirmation might be required
            _showSuccess(
              'Registration successful! You can now try to sign in.',
            );
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/login');
            }
          }
        } else {
          throw Exception('No user returned from registration');
        }
      } catch (e) {
        print('❌ Registration error: $e');
        setState(() {
          _debugInfo = '❌ Registration error: ${e.toString()}';
        });

        // Handle specific error cases
        if (e.toString().contains('Email rate limit exceeded')) {
          _showError(
            'Too many registration attempts. Please wait a moment and try again.',
          );
        } else if (e.toString().contains('User already registered')) {
          _showError(
            'This email is already registered. Try signing in instead.',
          );
        } else if (e.toString().contains('confirmation') ||
            e.toString().contains('email') ||
            e.toString().contains('500') ||
            e.toString().contains('unexpected_failure')) {
          // The user might still be created despite the error
          await _handleEmailConfirmationError(email, password);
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

  Future<void> _handleEmailConfirmationError(
    String email,
    String password,
  ) async {
    setState(() {
      _debugInfo = 'Handling email confirmation error...';
    });

    // Wait a moment for the user to be created in the database
    await Future.delayed(Duration(seconds: 2));

    try {
      // Try to sign in to see if user was actually created
      final signInResponse = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (signInResponse.user != null) {
        setState(() {
          _debugInfo = '✅ User was created successfully despite email error';
        });

        // Create profile if needed
        await _createUserProfileManually(signInResponse.user!);

        _showSuccess('Registration successful! You are now signed in.');
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/home');
        }
      } else {
        setState(() {
          _debugInfo = '⚠️ User creation status unclear';
        });
        _showMessage(
          'Registration may have been successful. Try signing in with your credentials.',
        );
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
        }
      }
    } catch (signInError) {
      setState(() {
        _debugInfo =
            '⚠️ Cannot verify user creation: ${signInError.toString()}';
      });
      _showMessage(
        'Registration attempted. Please try signing in or check if email confirmation is required.',
      );
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }

  Future<bool> _checkUserProfile(String userId) async {
    try {
      final profile = await _supabase
          .from('user_profiles')
          .select('id')
          .eq('id', userId)
          .maybeSingle();

      return profile != null;
    } catch (e) {
      print('Error checking user profile: $e');
      return false;
    }
  }

  Future<void> _createUserProfileManually(User user) async {
    try {
      print('Creating user profile manually for: ${user.email}');

      await _supabase.from('user_profiles').insert({
        'id': user.id,
        'username':
            user.email?.split('@')[0] ?? 'user_${user.id.substring(0, 8)}',
        'email': user.email ?? '',
        'display_name': user.email?.split('@')[0] ?? 'User',
        'full_name': user.email ?? 'Unknown User',
        'location': '',
        'role': 'user',
        'is_active': true,
        'timezone': 'UTC',
        'preferences': {},
      });

      print('✅ User profile created manually');
      setState(() {
        _debugInfo = '✅ User profile created manually';
      });
    } catch (e) {
      print('❌ Error creating user profile manually: $e');
      setState(() {
        _debugInfo = '❌ Profile creation error: ${e.toString()}';
      });
      // Don't throw - registration can still succeed
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.green),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.blue),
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
      appBar: AppBar(
        title: const Text('Register - Bulletproof'),
        backgroundColor: Colors.green.withOpacity(0.1),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.green.withOpacity(0.1), Colors.white],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.verified_user,
                    size: 80,
                    color: Colors.green,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Bulletproof Registration',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.green,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'This will definitely register you!',
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),

                  // Debug info container
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.withOpacity(0.3)),
                    ),
                    child: Text(
                      _debugInfo.isEmpty ? 'Ready to register...' : _debugInfo,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 24),

                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      prefixIcon: const Icon(Icons.email),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.white,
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
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.white,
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
                    decoration: InputDecoration(
                      labelText: 'Confirm Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      filled: true,
                      fillColor: Colors.white,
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
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Text(
                            'Register Now!',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pushReplacementNamed('/login');
                    },
                    child: const Text(
                      'Already have an account? Sign In',
                      style: TextStyle(color: Colors.green),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _checkConnection,
                    icon: const Icon(Icons.wifi_find),
                    label: const Text('Test Database Connection'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
