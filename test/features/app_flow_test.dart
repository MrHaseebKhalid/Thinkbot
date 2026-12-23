import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:think_bot/app/app_dependencies.dart';
import 'package:think_bot/core/errors/app_failure.dart';
import 'package:think_bot/app/thinkbot_app.dart';

import '../support/fakes.dart';

/// End-to-end flows through the real widgets with in-memory backends.
void main() {
  late FakeAuthRepository auth;
  late FakeAiRepository ai;

  Future<void> pumpApp(WidgetTester tester, {bool verify = false}) async {
    auth = FakeAuthRepository(requiresEmailVerification: verify);
    ai = FakeAiRepository();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ThinkBotApp(
        dependencies: AppDependencies(
          mode: BackendMode.local,
          auth: auth,
          chats: FakeChatRepository(),
          ai: ai,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> signUp(WidgetTester tester) async {
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Haseeb');
    await tester.enterText(find.byType(TextFormField).at(1), 'Khalid');
    await tester.enterText(find.byType(TextFormField).at(2), 'h@example.com');
    await tester.enterText(find.byType(TextFormField).at(3), 'password123');
    await tester.enterText(find.byType(TextFormField).at(4), 'password123');
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
  }

  testWidgets('sign up, chat, see the chat in history and log out', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Get Started'), findsOneWidget);

    await signUp(tester);
    expect(find.text('Hi Haseeb,'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Hi there');
    await tester.pump(); // Let the send button enable itself.
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Hi there'), findsOneWidget);
    expect(ai.requests.single.last.content, 'Hi there');

    await tester.tap(find.byTooltip('Chats'));
    await tester.pumpAndSettle();
    expect(find.text('Test Title'), findsOneWidget);

    await tester.tap(find.text('Haseeb Khalid'));
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);

    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
    expect(auth.currentUser, isNull);
  });

  testWidgets('sign-up form validates before submitting', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your email'), findsOneWidget);
    expect(auth.currentUser, isNull);
  });

  testWidgets('wrong password shows the error and stays on sign in', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('I already have an account'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'x@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'nope');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Incorrect email or password.'), findsOneWidget);
  });

  testWidgets('unverified accounts land on the verification screen', (
    tester,
  ) async {
    await pumpApp(tester, verify: true);
    await signUp(tester);
    expect(find.text("Verify it's you"), findsOneWidget);
    // Leave the screen so its polling timers are disposed.
    await tester.tap(find.text('Use a different account'));
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('a failed reply can be retried', (tester) async {
    await pumpApp(tester);
    await signUp(tester);
    ai.willFail(const AppFailure('The AI is busy.', code: 'unavailable'));
    await tester.enterText(find.byType(TextField).last, 'Question');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pumpAndSettle();
    expect(find.text('The AI is busy.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsNothing);
    expect(ai.requests, hasLength(2));
  });
}
