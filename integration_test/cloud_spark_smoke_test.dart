import 'package:campus_market/services/firebase_setup.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android Firebase client reaches the CampusMarket Spark project', (
    _,
  ) async {
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    expect(projectId, isNotEmpty, reason: 'Pass the shared Spark settings.');
    await initializeCampusFirebase();
    expect(Firebase.app().options.projectId, projectId);
    expect(campusStorage, isNull);
    expect(FirebaseAuth.instance.currentUser, isNull);
    expect(resolveListingPhoto('https://example.invalid/test.jpg'), isEmpty);

    final authFailure = isA<FirebaseAuthException>().having(
      (error) => error.code,
      'code',
      anyOf('invalid-credential', 'wrong-password', 'user-not-found'),
    );
    await expectLater(
      FirebaseAuth.instance
          .signInWithEmailAndPassword(
            email:
                'spark-check-${DateTime.now().microsecondsSinceEpoch}@example.invalid',
            password: 'invalid-${DateTime.now().microsecondsSinceEpoch}',
          )
          .timeout(const Duration(seconds: 20)),
      throwsA(authFailure),
    );

    const server = GetOptions(source: Source.server);
    await expectLater(
      FirebaseFirestore.instance
          .collection('listings')
          .limit(1)
          .get(server)
          .timeout(const Duration(seconds: 20)),
      throwsA(
        isA<FirebaseException>().having(
          (error) => error.code,
          'code',
          'permission-denied',
        ),
      ),
    );
  });
}
