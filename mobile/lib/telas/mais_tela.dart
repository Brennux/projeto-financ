import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_controller.dart';
import '../ui/preferencias.dart';
import '../ui/tema.dart';
import '../widgets/comuns.dart';
import '../widgets/visual.dart';
import 'categorias_tela.dart';
import 'household_tela.dart';
import 'orcamentos_tela.dart';
import 'recorrentes_tela.dart';
import 'whatsapp_tela.dart';

/// Perfil, gestao (orcamentos, categorias, recorrentes...), aparencia e sair.
class MaisTela extends StatelessWidget {
  const MaisTela({super.key, required this.onMudou});

  /// Chamado ao voltar de uma tela de gestao (categorias etc. podem ter mudado).
  final VoidCallback onMudou;

  Future<void> _abrir(BuildContext context, Widget tela) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));
    onMudou();
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.auth(context);
    final cores = context.cores;
    final usuario = auth.usuario;
    final agora = DateTime.now();

    final itens = [
      _ItemMenu(Icons.savings_rounded, 'Orçamentos',
          () => _abrir(context, OrcamentosTela(mes: DateTime(agora.year, agora.month)))),
      _ItemMenu(Icons.sell_rounded, 'Categorias',
          () => _abrir(context, const CategoriasTela())),
      _ItemMenu(Icons.event_repeat_rounded, 'Recorrentes',
          () => _abrir(context, const RecorrentesTela())),
      _ItemMenu(Icons.chat_rounded, 'WhatsApp',
          () => _abrir(context, const WhatsAppTela())),
      _ItemMenu(Icons.groups_rounded, 'Household',
          () => _abrir(context, const HouseholdTela())),
    ];

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 130),
      children: [
        const CabecalhoTela(titulo: 'Mais', voltar: false),
        Padding(
          padding: const EdgeInsets.fromLTRB(Espaco.margem, Espaco.topo, Espaco.margem, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Entrada(
                child: Painel(
                  gradiente: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [cores.primaria.withValues(alpha: 0.22), cores.primaria2.withValues(alpha: 0.10)],
                  ),
                  child: Row(
                    children: [
                      Avatar(nome: usuario?.nome ?? '', tamanho: 56),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(usuario?.nome ?? '',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
                            const SizedBox(height: 2),
                            Text(usuario?.email ?? '', style: TextStyle(fontSize: 13, color: cores.textoMudo)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Espaco.secao),
              const Entrada(indice: 1, child: TituloSecao('Gestão')),
              Entrada(
                indice: 1,
                child: Painel(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [for (final i in itens) i]),
                ),
              ),
              const SizedBox(height: Espaco.secao),
              const Entrada(indice: 2, child: TituloSecao('Aparência')),
              const Entrada(indice: 2, child: _Aparencia()),
              const SizedBox(height: Espaco.secao),
              Entrada(
                indice: 3,
                child: Painel(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: _ItemMenu(
                    Icons.logout_rounded,
                    'Sair da conta',
                    () async {
                      final ok = await confirmar(
                        context,
                        titulo: 'Sair da conta?',
                        mensagem: 'Você vai precisar entrar de novo com email e senha.',
                        acao: 'Sair',
                      );
                      if (ok && context.mounted) AppScope.lerAuth(context).sair();
                    },
                    perigoso: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ItemMenu extends StatelessWidget {
  const _ItemMenu(this.icone, this.titulo, this.onTap, {this.perigoso = false});

  final IconData icone;
  final String titulo;
  final VoidCallback onTap;
  final bool perigoso;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final cor = perigoso ? cores.perigo : cores.primaria;
    return Pressionavel(
      onTap: onTap,
      escala: 0.98,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            IconeCategoria(icone: icone, cor: cor, tamanho: 38),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo,
                      style: TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 15, color: perigoso ? cores.perigo : cores.texto)),
                ],
              ),
            ),
            if (!perigoso) Icon(Icons.chevron_right_rounded, color: cores.textoMudo),
          ],
        ),
      ),
    );
  }
}

class _Aparencia extends StatelessWidget {
  const _Aparencia();

  @override
  Widget build(BuildContext context) {
    final prefs = PreferenciasScope.de(context);
    final escuro = Theme.of(context).brightness == Brightness.dark;

    return Painel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Sobrescrito('Paleta'),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.3,
            children: [
              for (final p in Paleta.values)
                _AmostraPaleta(
                  paleta: p,
                  escuro: escuro,
                  ativa: prefs.paleta == p,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    prefs.paleta = p;
                  },
                ),
            ],
          ),
          const SizedBox(height: 18),
          const Sobrescrito('Tema'),
          const SizedBox(height: 10),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded), label: Text('Escuro')),
              ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded), label: Text('Claro')),
              ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_rounded), label: Text('Sistema')),
            ],
            selected: {prefs.modo},
            onSelectionChanged: (s) => prefs.modo = s.first,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(child: Text('Esconder valores', style: TextStyle(fontWeight: FontWeight.w600))),
              Switch(value: prefs.esconderValores, onChanged: (_) => prefs.alternarValores()),
            ],
          ),
        ],
      ),
    );
  }
}

class _AmostraPaleta extends StatelessWidget {
  const _AmostraPaleta({required this.paleta, required this.escuro, required this.ativa, required this.onTap});

  final Paleta paleta;
  final bool escuro;
  final bool ativa;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = criarTema(paleta, escuro ? Brightness.dark : Brightness.light).extension<CoresApp>()!;
    final cores = context.cores;
    return Pressionavel(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: tema.fundo,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ativa ? cores.primaria : cores.borda, width: ativa ? 2 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: tema.degrade),
              child: ativa ? Icon(Icons.check_rounded, size: 16, color: tema.textoPrimaria) : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                paleta.nome,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: tema.texto, fontWeight: FontWeight.w600, fontSize: 13.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
