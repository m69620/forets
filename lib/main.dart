import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.blueGrey[900],
        body: Column(
          children: [
            SizedBox(height: 120),
            Center(
              child: Image.asset(
                "assets/images/logoSerenit.png",
                width: 150,
                height: 150,
              ),
            ),
          ],
        ),

      ),
    );
  }
}
