import 'package:flutter/material.dart';
import '../../pages/login/login_page.dart';
import '../../pages/home/home_page.dart';
import '../../pages/splash/splash_page.dart';
import '../../pages/pedido/pedido_page.dart';
import '../../pages/cozinha/cozinha_home_page.dart'; // NOVA TELA

class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const home = '/home';
  static const pedido = '/pedido';
  static const cozinhaHome = '/cozinha-home'; // NOVA ROTA

  static Map<String, WidgetBuilder> routes = {
    splash: (_) => const SplashPage(),
    login: (_) => const LoginPage(),
    home: (_) => const HomePage(),
    pedido: (_) => const PedidoPage(),
    cozinhaHome: (_) => const CozinhaHomePage(), // NOVA ROTA
  };
}
