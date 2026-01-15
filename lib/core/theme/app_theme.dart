import 'package:flutter/material.dart';

class AppTheme {
    static final ThemeData lightTheme = ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
    );

    static final darkTheme = ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blue,
            brightness: Brightness.dark,
        ),
        useMaterial3: true,
    );
}