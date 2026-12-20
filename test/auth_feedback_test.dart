import 'dart:async';

import 'package:campus_market/models/market_user.dart';
import 'package:campus_market/screens/account_screens.dart';
import 'package:campus_market/services/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FeedbackAuth extends Fake implements AuthService {
  Completer<void>? pendingSignIn;
  String? signUpErrorCode;
  int signUpCalls = 0;

  @override
  Future<void> signIn({required String email, required String password}) =>
      pendingSignIn!.future;

  @override
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    signUpCalls += 1;
    throw FirebaseAuthException(code: signUpErrorCode!);
  }
}

class _VerificationUser extends Fake implements User {
  _VerificationUser({this.uid = 'verification-test-user'});

  @override
  final String uid;
  @override
  final String email = 'test@sabanciuniv.edu';
  @override
  String? displayName = 'Test Student';
  @override
  String? get photoURL => null;

  @override
  bool emailVerified = false;
  late VoidCallback onReload;
  bool tokenRefreshFails = true;
  bool nameUpdateFails = false;
  bool deliveryFails = false;
  int sendCount = 0;

  @override
  Future<void> updateDisplayName(String? name) async {
    if (nameUpdateFails) {
      throw FirebaseAuthException(code: 'network-request-failed');
    }
    displayName = name;
  }

  @override
  Future<void> sendEmailVerification([ActionCodeSettings? settings]) async {
    sendCount++;
    if (deliveryFails) {
      throw FirebaseAuthException(code: 'too-many-requests');
    }
  }

  @override
  Future<void> reload() async {
    emailVerified = true;
    onReload();
  }

  @override
  Future<String?> getIdToken([bool forceRefresh = false]) async {
    expect(forceRefresh, isTrue);
    if (tokenRefreshFails) {
      throw FirebaseAuthException(code: 'network-request-failed');
    }
    return 'fresh-test-token';
  }
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.user);
  @override
  final User user;
}

class _VerificationAuth extends Fake implements FirebaseAuth {
  _VerificationAuth(this.currentUser) {
    currentUser.onReload = emit;
  }

  @override
  _VerificationUser currentUser;
  final changes = StreamController<User?>.broadcast(sync: true);

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    expect(email, currentUser.email);
    return _Credential(currentUser);
  }

  @override
  Future<void> signOut() async => changes.add(null);

  void emit() => changes.add(currentUser);

  @override
  Stream<User?> userChanges() => changes.stream;
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _enter(WidgetTester tester, String label, String text) async {
  final field = _field(label);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  testWidgets('signup retries the name independently of email delivery', (
    tester,
  ) async {
    final user = _VerificationUser()
      ..displayName = null
      ..nameUpdateFails = true
      ..deliveryFails = true
      ..tokenRefreshFails = false;
    final firebase = _VerificationAuth(user);
    final service = AuthService(auth: firebase);
    addTearDown(firebase.changes.close);
    await service.signUp(
      name: '  Campus Seller  ',
      email: '  TEST@SABANCIUNIV.EDU ',
      password: 'test-password',
    );
    expect(user.sendCount, 1);
    await tester.pumpWidget(
      MaterialApp(
        home: VerifyEmailScreen(authService: service, email: user.email),
      ),
    );
    final warning = find.textContaining('Your name could not be saved');
    expect(warning, findsOneWidget);
    expect(
      find.textContaining('The verification email could not be sent'),
      findsOneWidget,
    );
    user.deliveryFails = false;
    await _tap(tester, find.text('Resend verification email'));
    await tester.pumpAndSettle();
    expect(user.sendCount, 2);
    expect(find.text('A new verification link was requested.'), findsOneWidget);
    expect(warning, findsOneWidget);

    final check = find.text('I have verified my email');
    await _tap(tester, check);
    await tester.pumpAndSettle();
    expect(find.text('Check your connection and try again.'), findsOneWidget);
    expect(user.emailVerified, isFalse);
    user.nameUpdateFails = false;
    await _tap(tester, check);
    await tester.pumpAndSettle();
    expect(user.displayName, 'Campus Seller');
    expect(user.emailVerified, isTrue);
    expect(warning, findsNothing);
    expect(user.sendCount, 2);
  });

  test('a pending signup cannot affect another UID', () async {
    final original = _VerificationUser()
      ..nameUpdateFails = true
      ..deliveryFails = true;
    final firebase = _VerificationAuth(original);
    final service = AuthService(auth: firebase);
    addTearDown(firebase.changes.close);
    await service.signUp(
      name: 'First user',
      email: original.email,
      password: 'test-password',
    );
    expect(service.needsNameRetry, isTrue);
    expect(service.verificationDeliveryError, isNotNull);
    firebase.currentUser = _VerificationUser(uid: 'other-user');
    expect(service.needsNameRetry, isFalse);
    expect(service.verificationDeliveryError, isNull);
    firebase.currentUser = original;
    await service.signOut();
    expect(service.needsNameRetry, isFalse);
    expect(service.verificationDeliveryError, isNull);
  });

  test('rejects non-campus addresses before invoking Firebase', () async {
    final firebase = _VerificationAuth(_VerificationUser());
    final service = AuthService(auth: firebase);
    addTearDown(firebase.changes.close);
    for (final email in [
      'x@example.org',
      'x@y@sabanciuniv.edu',
      'x\tz@sabanciuniv.edu',
    ]) {
      await expectLater(
        service.signIn(email: email, password: 'test-password'),
        throwsA(
          isA<FirebaseAuthException>().having(
            (e) => e.code,
            'code',
            'campus-email-required',
          ),
        ),
      );
    }
  });

  test(
    'verification keeps Home gated while the ID token refresh has failed',
    () async {
      final user = _VerificationUser();
      final firebase = _VerificationAuth(user);
      final service = AuthService(auth: firebase);
      final session = StreamIterator<MarketUser?>(service.userChanges);
      addTearDown(() async {
        await session.cancel();
        await firebase.changes.close();
      });

      final initial = session.moveNext();
      firebase.emit();
      expect(await initial, isTrue);
      expect(session.current?.isCampusMember, isFalse);

      final failedRefresh = session.moveNext();
      await expectLater(
        service.checkVerification(),
        throwsA(isA<FirebaseAuthException>()),
      );
      expect(await failedRefresh, isTrue);
      expect(session.current?.isCampusMember, isFalse);

      user.tokenRefreshFails = false;
      final recovered = session.moveNext();
      expect(await service.checkVerification(), isTrue);
      expect(await recovered, isTrue);
      expect(session.current?.isCampusMember, isTrue);
    },
  );

  testWidgets('login reports Firebase errors and allows correction and retry', (
    tester,
  ) async {
    final auth = _FeedbackAuth();
    await tester.pumpWidget(MaterialApp(home: LoginScreen(authService: auth)));
    await _enter(tester, 'University email', 'test@sabanciuniv.edu');
    await _enter(tester, 'Password', 'test-password');
    final button = find.widgetWithText(ElevatedButton, 'Log in');

    for (final failure in {
      'invalid-credential': 'The email or password is incorrect.',
      'network-request-failed': 'Check your connection and try again.',
    }.entries) {
      final request = Completer<void>();
      auth.pendingSignIn = request;
      await _tap(tester, button);
      expect(tester.widget<ElevatedButton>(button).onPressed, isNull);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      request.completeError(FirebaseAuthException(code: failure.key));
      await tester.pumpAndSettle();

      expect(find.text(failure.value), findsOneWidget);
      expect(tester.widget<ElevatedButton>(button).onPressed, isNotNull);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    }
  });

  testWidgets('signup reports form and Firebase password or email errors', (
    tester,
  ) async {
    final auth = _FeedbackAuth();
    await tester.pumpWidget(MaterialApp(home: LoginScreen(authService: auth)));
    await _tap(tester, find.text('Create an account'));
    await tester.pumpAndSettle();

    await _enter(tester, 'Full name', 'Test Student');
    await _enter(tester, 'University email', 'test@sabanciuniv.edu');
    await _enter(tester, 'Password', 'short');
    await _enter(tester, 'Confirm password', 'short');
    final button = find.widgetWithText(ElevatedButton, 'Sign up');
    await _tap(tester, button);
    expect(find.text('Use at least 6 characters.'), findsOneWidget);
    expect(auth.signUpCalls, 0);

    await _enter(tester, 'Password', 'test-password');
    await _enter(tester, 'Confirm password', 'test-password');
    for (final failure in {
      'email-already-in-use':
          'This email already has an account. Log in instead.',
      'weak-password': 'Choose a stronger password with at least 6 characters.',
    }.entries) {
      auth.signUpErrorCode = failure.key;
      await _tap(tester, button);
      await tester.pumpAndSettle();
      expect(find.text(failure.value), findsOneWidget);
      expect(tester.widget<ElevatedButton>(button).onPressed, isNotNull);
    }
    expect(auth.signUpCalls, 2);
  });
}
