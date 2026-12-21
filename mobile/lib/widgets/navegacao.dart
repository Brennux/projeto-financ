import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/tema.dart';
import 'visual.dart';

class ItemNavegacao {
  const ItemNavegacao(this.icone, this.iconeAtivo, this.rotulo);

  final IconData icone;
  final IconData iconeAtivo;
  final String rotulo;
}

/// Barra flutuante de vidro: a pilula com o degrade da paleta desliza ate o
/// item ativo (como a barra lateral do site). O "+" fica a parte, sempre a mao.
class BarraNavegacao extends StatelessWidget {
  const BarraNavegacao({
    super.key,
    required this.itens,
    required this.indice,
    required this.onSelecionar,
    required this.onAdicionar,
  });

  final List<ItemNavegacao> itens;
  final int indice;
  final ValueChanged<int> onSelecionar;
  final VoidCallback onAdicionar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final baixo = MediaQuery.of(context).padding.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, baixo > 0 ? baixo : 14),
      child: Row(
        children: [
          Expanded(
            child: Vidro(
              padding: const EdgeInsets.all(6),
              child: SizedBox(
                height: 54,
                child: LayoutBuilder(
                  builder: (context, restricoes) {
                    final largura = restricoes.maxWidth / itens.length;
                    return Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 480),
                          curve: curvaSuave,
                          left: largura * indice,
                          top: 0,
                          bottom: 0,
                          width: largura,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: cores.degrade,
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: cores.brilho(0.9),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 0; i < itens.length; i++)
                              Expanded(
                                child: _Botao(
                                  item: itens[i],
                                  ativo: i == indice,
                                  onTap: () => onSelecionar(i),
                                ),
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            button: true,
            label: 'Novo lançamento',
            child: Pressionavel(
              onTap: onAdicionar,
              escala: 0.88,
              child: Container(
                width: 66,
                height: 66,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: cores.degrade,
                  boxShadow: cores.brilho(1.2),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
                ),
                child: Icon(Icons.add_rounded, size: 32, color: cores.textoPrimaria),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Botao extends StatelessWidget {
  const _Botao({required this.item, required this.ativo, required this.onTap});

  final ItemNavegacao item;
  final bool ativo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final cor = ativo ? cores.textoPrimaria : cores.textoMudo;
    return Semantics(
      selected: ativo,
      button: true,
      label: item.rotulo,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!ativo) HapticFeedback.selectionClick();
          onTap();
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: ativo ? 1.08 : 1,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: Icon(ativo ? item.iconeAtivo : item.icone, size: 22, color: cor),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontFamily: fonteApp,
                fontSize: 10.5,
                fontWeight: ativo ? FontWeight.w600 : FontWeight.w500,
                color: cor,
              ),
              child: Text(item.rotulo, maxLines: 1, overflow: TextOverflow.clip),
            ),
          ],
        ),
      ),
    );
  }
}
