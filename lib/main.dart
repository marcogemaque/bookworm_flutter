import 'package:flutter/material.dart';

import 'package:bookworm/pages/homepage.dart';

import 'database_helper.dart';
import 'snowfall.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dbHelper = DatabaseHelper.instance;
  await dbHelper.database;
  await dbHelper.seedDatabaseIfEmpty();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bookworm',
      builder: (context, child) => Stack(
        fit: StackFit.expand,
        children: [
          child!,
          if (DateTime.now().month == DateTime.december &&
              !MediaQuery.disableAnimationsOf(context))
            const IgnorePointer(child: Snowfall()),
        ],
      ),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.orange),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}
