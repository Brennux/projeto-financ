import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../ui/categoria_visual.dart';
import '../ui/formatos.dart';
import '../ui/tema.dart';

/// Linha de um lancamento (painel e extrato).
class TransacaoTile extends StatelessWidget {
  const TransacaoTile({super.key, required this.transacao, this.categoria, this.onTap});

  final Transacao transacao;
  final Categoria? categoria;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = transacao;
    final cor = corDaChave(categoria?.cor, Theme.of(context).brightness);
    final detalhes = [
      t.categoria,
      if (t.parcelaNumero != null && t.parcelaTotal != null) '${t.parcelaNumero}/${t.parcelaTotal}',
      if (t.cartaoNome != null) t.cartaoNome!,
      if (t.autorNome != null) primeiroNome(t.autorNome!),
    ].join(' · ');
    final receita = t.tipo == Tipo.receita;

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: cor.withValues(alpha: 0.15),
        foregroundColor: cor,
        child: Icon(iconeDaChave(categoria?.icone), size: 20),
      ),
      title: Text(t.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(detalhes, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(
        '${receita ? '+' : '−'} ${moeda(t.valor)}',
        style: TextStyle(fontWeight: FontWeight.w600, color: receita ? corReceita : null),
      ),
    );
  }
}

/// Erro de carregamento com botao de tentar de novo. Rolavel, pra funcionar
/// dentro de um RefreshIndicator.
class MensagemErro extends StatelessWidget {
  const MensagemErro({super.key, required this.mensagem, required this.onTentarDeNovo});

  final String mensagem;
  final VoidCallback onTentarDeNovo;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 48),
        Icon(Icons.cloud_off_outlined, size: 48, color: Theme.of(context).colorScheme.outline),
        const SizedBox(height: 16),
        Text(mensagem, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 16),
        Center(
          child: FilledButton.tonal(onPressed: onTentarDeNovo, child: const Text('Tentar de novo')),
        ),
      ],
    );
  }
}

/// Lista vazia (rolavel, pelo mesmo motivo do MensagemErro).
class EstadoVazio extends StatelessWidget {
  const EstadoVazio({super.key, required this.icone, required this.mensagem});

  final IconData icone;
  final String mensagem;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 48),
        Icon(icone, size: 48, color: Theme.of(context).colorScheme.outline),
        const SizedBox(height: 16),
        Text(mensagem, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
      ],
    );
  }
}

/// "< Dezembro de 2026 >" no topo do app.
class SeletorMes extends StatelessWidget {
  const SeletorMes({super.key, required this.mes, required this.onMudar});

  final DateTime mes;
  final ValueChanged<DateTime> onMudar;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Mês anterior',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => onMudar(DateTime(mes.year, mes.month - 1)),
        ),
        Text(mesPorExtenso(mes), style: Theme.of(context).textTheme.titleMedium),
        IconButton(
          tooltip: 'Próximo mês',
          icon: const Icon(Icons.chevron_right),
          onPressed: () => onMudar(DateTime(mes.year, mes.month + 1)),
        ),
      ],
    );
  }
}

/// Mensagem pra mostrar na tela: a do servidor quando houver, senao uma generica
/// (erro de leitura da resposta, armazenamento etc.).
String mensagemDeErro(Object erro) =>
    erro is ApiException ? erro.mensagem : 'Algo deu errado. Tente de novo.';
