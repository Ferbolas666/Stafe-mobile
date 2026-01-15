import 'package:flutter/material.dart';
import '../../pages/login/login_page.dart';
import '../../pages/home/home_page.dart';
import '../../pages/splash/splash_page.dart';
import '../../pages/pedido/pedido_page.dart';

class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const home = '/home';
  static const pedido = '/pedido';

  static Map<String, WidgetBuilder> routes = {
    splash: (_) => const SplashPage(),
    login: (_) => const LoginPage(),
    home: (_) => const HomePage(),
    pedido: (_) => const PedidoPage(),
  };
}
