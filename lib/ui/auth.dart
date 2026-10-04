import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final email = TextEditingController(), password = TextEditingController();
  bool register = false, busy = false;
  String? message;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit({bool reset = false}) async {
    if (email.text.trim().isEmpty || (!reset && password.text.length < 6)) {
      setState(() => message = 'Укажите email и пароль не короче 6 символов.');
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (reset) {
        await FirebaseAuth.instance.sendPasswordResetEmail(
          email: email.text.trim(),
        );
        if (mounted) {
          setState(
            () => message = 'Если аккаунт существует, письмо для восстановления отправлено.',
          );
        }
      } else if (register) {
        final result = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(
              email: email.text.trim(),
              password: password.text,
            );
        await FirebaseFirestore.instance.doc('users/${result.user!.uid}').set({
          'registeredAt': FieldValue.serverTimestamp(),
        });
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      final messages = {
        'email-already-in-use': 'Этот email уже зарегистрирован.',
        'invalid-email': 'Проверьте email.',
        'invalid-credential': 'Не удалось войти. Проверьте email и пароль.',
        'weak-password': 'Выберите более длинный пароль.',
        'network-request-failed': 'Для первого входа нужен интернет.',
        'too-many-requests': 'Слишком много попыток. Попробуйте позже.',
      };
      if (mounted) {
        setState(
          () => message =
              messages[e.code] ??
              'Не удалось выполнить запрос. Попробуйте позже.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = 'Сервис временно недоступен. Попробуйте позже.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.spa_rounded, size: 64, color: Color(0xFF526B47)),
              const SizedBox(height: 16),
              Text(
                'MyHero',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Меньше хаоса. Больше маленьких побед.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              Text(
                register ? 'Начнём вашу историю' : 'С возвращением',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Пароль'),
                onSubmitted: (_) {
                  if (!busy) submit();
                },
              ),
              if (message != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    message!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: busy ? null : () => submit(),
                child: Text(
                  busy
                      ? 'Подождите…'
                      : register
                      ? 'Создать аккаунт'
                      : 'Войти',
                ),
              ),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        register = !register;
                        message = null;
                      }),
                child: Text(register ? 'Уже есть аккаунт' : 'Создать аккаунт'),
              ),
              TextButton(
                onPressed: busy ? null : () => submit(reset: true),
                child: const Text('Восстановить пароль'),
              ),
              const Text(
                'Для первого входа нужен интернет. После входа задачи и план доступны офлайн.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
