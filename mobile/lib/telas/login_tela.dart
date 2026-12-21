import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';

class LoginTela extends StatefulWidget {
  const LoginTela({super.key});

  @override
  State<LoginTela> createState() => _LoginTelaState();
}

class _LoginTelaState extends State<LoginTela> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _senha = TextEditingController();
  bool _mostrarSenha = false;
  bool _entrando = false;
  String? _erro;

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_form.currentState!.validate()) {
      HapticFeedback.heavyImpact();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _entrando = true;
      _erro = null;
    });
    try {
      // Deu certo: o AppScope troca esta tela pela inicial sozinho.
      await AppScope.lerAuth(context).entrar(_email.text, _senha.text);
    } catch (e) {
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _erro = mensagemDeErro(e));
    } finally {
      if (mounted) setState(() => _entrando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FundoAmbiente(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _form,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Entrada(
                          child: Center(
                            child: Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                gradient: cores.degrade,
                                boxShadow: cores.brilho(1.4),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                              ),
                              child: Icon(Icons.account_balance_wallet_rounded, size: 36, color: cores.textoPrimaria),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Entrada(
                          indice: 1,
                          child: Text(
                            'Financ',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -1.2),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Entrada(
                          indice: 1,
                          child: Text(
                            'As finanças da casa, no bolso.\nEntre com a mesma conta do site.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cores.textoMudo, height: 1.4),
                          ),
                        ),
                        const SizedBox(height: 32),
                        Entrada(
                          indice: 2,
                          child: Painel(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: _email,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    prefixIcon: Icon(Icons.alternate_email_rounded),
                                  ),
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  autofillHints: const [AutofillHints.email, AutofillHints.username],
                                  validator: (v) => (v == null || !v.contains('@')) ? 'Informe um email válido.' : null,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _senha,
                                  decoration: InputDecoration(
                                    labelText: 'Senha',
                                    prefixIcon: const Icon(Icons.lock_rounded),
                                    suffixIcon: IconButton(
                                      tooltip: _mostrarSenha ? 'Esconder senha' : 'Mostrar senha',
                                      icon: Icon(_mostrarSenha ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                                      onPressed: () => setState(() => _mostrarSenha = !_mostrarSenha),
                                    ),
                                  ),
                                  obscureText: !_mostrarSenha,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.password],
                                  onFieldSubmitted: (_) => _entrar(),
                                  validator: (v) => (v == null || v.isEmpty) ? 'Informe sua senha.' : null,
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 250),
                                  curve: curvaSuave,
                                  child: _erro == null
                                      ? const SizedBox(width: double.infinity)
                                      : Padding(
                                          padding: const EdgeInsets.only(top: 14),
                                          child: Container(
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color: cores.perigo.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(14),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(Icons.error_rounded, size: 18, color: cores.perigo),
                                                const SizedBox(width: 8),
                                                Expanded(child: Text(_erro!, style: TextStyle(color: cores.perigo))),
                                              ],
                                            ),
                                          ),
                                        ),
                                ),
                                const SizedBox(height: 18),
                                BotaoPrincipal(
                                  rotulo: 'Entrar',
                                  carregando: _entrando,
                                  onTap: _entrar,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Entrada(
                          indice: 3,
                          child: Text(
                            'Ainda não tem conta? Crie pelo site.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: cores.textoMudo, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botao cheio com o degrade da paleta e brilho colorido.
class BotaoPrincipal extends StatelessWidget {
  const BotaoPrincipal({super.key, required this.rotulo, required this.onTap, this.carregando = false, this.icone});

  final String rotulo;
  final VoidCallback? onTap;
  final bool carregando;
  final IconData? icone;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final ativo = onTap != null && !carregando;
    return Pressionavel(
      onTap: ativo ? onTap : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: onTap == null ? 0.5 : 1,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: cores.degrade,
            borderRadius: BorderRadius.circular(18),
            boxShadow: cores.brilho(),
            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          ),
          child: carregando
              ? SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: cores.textoPrimaria),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icone != null) ...[Icon(icone, color: cores.textoPrimaria, size: 20), const SizedBox(width: 8)],
                    Text(
                      rotulo,
                      style: TextStyle(color: cores.textoPrimaria, fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
