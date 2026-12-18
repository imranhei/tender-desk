// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'session.dart';
import 'style.dart';
import 'login_page.dart';
import 'websites_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TenderDeskApp());
}

class TenderDeskApp extends StatefulWidget {
  const TenderDeskApp({super.key, this.session});
  final Session? session;
  @override
  State<TenderDeskApp> createState() => _TenderDeskAppState();
}

class _TenderDeskAppState extends State<TenderDeskApp> {
  late final Session session = widget.session ?? Session();
  @override
  void dispose() {
    if (widget.session == null) session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) => MaterialApp(
          // Replace the entire navigator on sign-out, including open sheets.
          key: ValueKey(session.user?.id),
          title: 'Tender Mate',
          debugShowCheckedModeBanner: false,
          theme: appTheme(),
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.dark,
            child: child!,
          ),
          home:
              session.user == null ? LoginPage(session) : WebsitesPage(session),
        ),
      );
}
