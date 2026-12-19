import 'package:material_ui/material_ui.dart';

import '../api/models.dart';
import '../auth/auth_controller.dart';
import '../widgets/comuns.dart';
import 'painel_tela.dart';
import 'transacao_form_tela.dart';
import 'transacoes_tela.dart';

/// Casca do app logado: mes escolhido no topo, abas Painel/Extrato embaixo.
class InicioTela extends StatefulWidget {
  const InicioTela({super.key});

  @override
  State<InicioTela> createState() => _InicioTelaState();
}

class _InicioTelaState extends State<InicioTela> {
  int _aba = 0;
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);

  /// Incrementa depois de salvar/excluir -- as abas recarregam.
  int _versao = 0;

  Future<void> _abrirFormulario([Transacao? transacao]) async {
    final mensagem = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => TransacaoFormTela(transacao: transacao)),
    );
    if (mensagem == null || !mounted) return;
    setState(() => _versao++);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensagem)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.auth(context);

    return Scaffold(
      appBar: AppBar(
        title: SeletorMes(mes: _mes, onMudar: (mes) => setState(() => _mes = mes)),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Conta',
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (opcao) {
              if (opcao == 'sair') auth.sair();
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                enabled: false,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(auth.usuario?.nome ?? ''),
                  subtitle: Text(auth.usuario?.email ?? ''),
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'sair',
                child: ListTile(contentPadding: EdgeInsets.zero, leading: Icon(Icons.logout), title: Text('Sair')),
              ),
            ],
          ),
        ],
      ),
      body: IndexedStack(
        index: _aba,
        children: [
          PainelTela(
            mes: _mes,
            versao: _versao,
            onAbrirTransacao: _abrirFormulario,
            onVerTodas: () => setState(() => _aba = 1),
          ),
          TransacoesTela(mes: _mes, versao: _versao, onAbrirTransacao: _abrirFormulario),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.add),
        label: const Text('Lançar'),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (aba) => setState(() => _aba = aba),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.space_dashboard_outlined), selectedIcon: Icon(Icons.space_dashboard), label: 'Painel'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Extrato'),
        ],
      ),
    );
  }
}
