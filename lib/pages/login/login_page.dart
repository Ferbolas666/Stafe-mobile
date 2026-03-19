import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/routes/app_routes.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';

Future<void> openLink(String url) async {
  final uri = Uri.parse(url);
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    debugPrint('Não foi possível abrir $url');
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController usuarioController = TextEditingController();
  final TextEditingController senhaController = TextEditingController();
  bool senhaVisivel = false;
  bool isCozinhaLogin = false; // Controla se é login da cozinha

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Logo no topo
                Image.asset(
                  'assets/images/labubu.jpg',
                  width: 120,
                  height: 120,
                ),
                const SizedBox(height: 24),

                // Nome do app
                Text(
                  isCozinhaLogin ? "Santa Fé\nCozinha" : "Santa Fé\nRefeições",
                  style: GoogleFonts.poppins(
                    color: isCozinhaLogin
                        ? Colors.orange.shade700
                        : Colors.black87,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                // Botão alternador de tipo de login
                Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton(
                        onPressed: !isCozinhaLogin
                            ? null
                            : () {
                                setState(() {
                                  isCozinhaLogin = false;
                                  usuarioController.clear();
                                  senhaController.clear();
                                });
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: !isCozinhaLogin
                              ? Colors.black87
                              : Colors.transparent,
                          foregroundColor: !isCozinhaLogin
                              ? Colors.white
                              : Colors.black54,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: const Text('Cliente/Funcionário'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: isCozinhaLogin
                            ? null
                            : () {
                                setState(() {
                                  isCozinhaLogin = true;
                                  usuarioController.clear();
                                  senhaController.clear();
                                });
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isCozinhaLogin
                              ? Colors.orange.shade700
                              : Colors.transparent,
                          foregroundColor: isCozinhaLogin
                              ? Colors.white
                              : Colors.black54,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: const Text('Cozinha'),
                      ),
                    ],
                  ),
                ),

                // Campo Usuário/Login
                TextField(
                  controller: usuarioController,
                  keyboardType: TextInputType.text,
                  style: const TextStyle(color: Colors.black87),
                  decoration: InputDecoration(
                    hintText: isCozinhaLogin ? "Login da Cozinha" : "Usuário",
                    hintStyle: const TextStyle(color: Colors.black38),
                    prefixIcon: const Icon(Icons.person, color: Colors.black38),
                    filled: true,
                    fillColor: Colors.grey.shade200,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Campo Senha
                TextField(
                  controller: senhaController,
                  obscureText: !senhaVisivel,
                  style: const TextStyle(color: Colors.black87),
                  decoration: InputDecoration(
                    hintText: "Senha",
                    hintStyle: const TextStyle(color: Colors.black38),
                    prefixIcon: const Icon(Icons.lock, color: Colors.black38),
                    suffixIcon: IconButton(
                      icon: Icon(
                        senhaVisivel ? Icons.visibility : Icons.visibility_off,
                        color: Colors.black38,
                      ),
                      onPressed: () {
                        setState(() {
                          senhaVisivel = !senhaVisivel;
                        });
                      },
                    ),
                    filled: true,
                    fillColor: Colors.grey.shade200,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                // Botão Entrar
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      final auth = context.read<AuthProvider>();

                      bool ok;

                      if (isCozinhaLogin) {
                        // Login da cozinha
                        ok = await auth.loginCozinha(
                          usuarioController.text.trim(),
                          senhaController.text.trim(),
                        );

                        if (!mounted) return;

                        if (ok) {
                          Navigator.pushReplacementNamed(
                            context,
                            AppRoutes.cozinhaHome,
                          );
                        } else {
                          showErroSenha(context, isCozinhaLogin: true);
                        }
                      } else {
                        // Login normal (cliente/funcionário)
                        ok = await auth.login(
                          usuarioController.text.trim(),
                          senhaController.text.trim(),
                        );

                        if (!mounted) return;

                        if (ok) {
                          Navigator.pushReplacementNamed(
                            context,
                            AppRoutes.home,
                          );
                        } else {
                          showErroSenha(context, isCozinhaLogin: false);
                        }
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isCozinhaLogin
                          ? Colors.orange.shade700
                          : Colors.black87,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      isCozinhaLogin ? "Entrar na Cozinha" : "Entrar",
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Esqueceu a senha (apenas para login normal)
                if (!isCozinhaLogin)
                  TextButton(
                    onPressed: () {},
                    child: Text(
                      "Esqueceu a senha?",
                      style: GoogleFonts.poppins(
                        color: Colors.black38,
                        fontSize: 14,
                      ),
                    ),
                  ),
                const SizedBox(height: 48),

                // Rodapé Versatil
                GestureDetector(
                  onTap: () {
                    showDialog(
                      context: context,
                      barrierColor: Colors.black.withOpacity(0.4),
                      builder: (context) {
                        return Dialog(
                          backgroundColor: Colors.white,
                          insetPadding: const EdgeInsets.symmetric(
                            horizontal: 22,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset(
                                  'assets/images/versatil_logo.png',
                                  width: 64,
                                  height: 64,
                                ),

                                const SizedBox(height: 14),

                                Text(
                                  'Versatil Informática',
                                  style: GoogleFonts.poppins(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),

                                const SizedBox(height: 4),

                                Text(
                                  'Soluções em alimentação corporativa',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    color: Colors.black54,
                                  ),
                                  textAlign: TextAlign.center,
                                ),

                                const SizedBox(height: 24),

                                _linkCardClean(
                                  icon: Icons.phone_outlined,
                                  title: 'Entrar em contato',
                                  subtitle: 'WhatsApp e telefone',
                                  onTap: () {
                                    openLink('https://wa.me/5518996223092');
                                  },
                                ),

                                const SizedBox(height: 12),

                                _linkCardClean(
                                  icon: Icons.language_outlined,
                                  title: 'Nosso site',
                                  subtitle: 'Acesse nosso portal',
                                  onTap: () {
                                    openLink(
                                      'https://www.versatilinformatica.com.br',
                                    );
                                  },
                                ),

                                const SizedBox(height: 12),

                                _linkCardClean(
                                  icon: Icons.camera_alt_outlined,
                                  title: 'Instagram',
                                  subtitle: '@versatilinf',
                                  onTap: () {
                                    openLink(
                                      'https://www.instagram.com/versatilinf',
                                    );
                                  },
                                ),

                                const SizedBox(height: 24),

                                Divider(color: Colors.grey.shade200),

                                const SizedBox(height: 8),

                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: Text(
                                    'Fechar',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 16,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/images/versatil_logo.png',
                          width: 16,
                          height: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          "Versatil Informática",
                          style: GoogleFonts.poppins(
                            color: Colors.black38,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linkCardClean({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 6,
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.black87),
            ),

            const SizedBox(width: 14),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

void showErroSenha(BuildContext context, {bool isCozinhaLogin = false}) {
  showDialog(
    context: context,
    barrierColor: Colors.black.withOpacity(0.45),
    builder: (context) {
      return Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_outline,
                  color: Colors.red.shade400,
                  size: 30,
                ),
              ),

              const SizedBox(height: 16),

              Text(
                isCozinhaLogin
                    ? 'Login da Cozinha Incorreto'
                    : 'Senha incorreta',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                isCozinhaLogin
                    ? 'Verifique seu login da cozinha e senha.'
                    : 'Verifique seu usuário e senha.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 14, color: Colors.black54),
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isCozinhaLogin
                        ? Colors.orange.shade700
                        : Colors.black87,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Tentar novamente',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
