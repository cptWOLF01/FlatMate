import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

class Cottage extends StatelessWidget {
  const Cottage({super.key});
  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '''<svg viewBox="0 0 360 220" xmlns="http://www.w3.org/2000/svg">
 <defs>
 <linearGradient id="wall" x2="0" y2="1"><stop stop-color="#10B981"/><stop offset="1" stop-color="#064E3B"/></linearGradient>
 <linearGradient id="roof" x2="1" y2="1"><stop stop-color="#515157"/><stop offset="1" stop-color="#18181B"/></linearGradient>
 </defs>
 <g fill="none" stroke="#303034">
 <path d="M5 124L180 36 355 124 180 212Z M45 124L180 56 315 124 180 192Z M90 124L180 79 270 124 180 169Z"/>
 <path stroke-dasharray="3 5" d="M180 7V213M10 80L264 207M349 80L95 207"/>
 </g>
 <g stroke="#09090B" stroke-width="2" stroke-linejoin="round">
 <path fill="#18181b" stroke="#434346" d="M45 121L180 54 315 121V131L180 199 45 131Z"/>
 <path fill="#26262a" d="M45 121L180 54 315 121 180 189Z"/>
 <path fill="#a1a1aa" d="M146 146L119 159 149 174 178 158Z"/>
 <path fill="#e4e4e7" d="M97 131V77L145 46 205 97V163Z"/>
 <path fill="url(#wall)" d="M205 163V97L266 66V132Z"/>
 <path fill="#343439" d="M124 145V99L152 113V157Z"/>
 <path fill="#10b981" d="M164 116L193 130V149L164 135Z"/>
 <path fill="#092c23" d="M218 107L251 90V119L218 136Z"/>
 <path stroke="#10B981" d="M235 99V127M218 121L251 104"/>
 <path fill="url(#roof)" d="M86 78L139 26 211 104 200 109 139 46 96 83Z"/>
 <path fill="url(#wall)" d="M139 26L204 4 277 75 211 104Z"/>
 <path stroke="#50deb0" stroke-width="1" fill="none" d="M155 21L227 97M171 15L244 90M187 10L260 82"/>
 <path fill="#18181b" d="M204 36V10L221 17V52Z"/>
 <path fill="#52525b" d="M221 17L231 12V45L221 52Z"/>
 <path fill="#a1a1aa" d="M204 10L215 6 231 12 221 17Z"/>
 <path fill="url(#wall)" d="M69 134L81 84 93 134 81 141Z M264 140L277 86 290 140 277 147Z"/>
 </g>
 <g fill="#10b981"><circle cx="38" cy="107" r="3"/><circle cx="326" cy="139" r="3"/><path d="M84 26L86 34 94 36 86 38 84 46 82 38 74 36 82 34Z M300 40L302 48 310 50 302 52 300 60 298 52 290 50 298 48Z"/></g></svg>'''
        .replaceAll(
          RegExp('#10b981', caseSensitive: false),
          '#${Theme.of(context).colorScheme.primary.toARGB32().toRadixString(16).substring(2)}',
        )
        .replaceAll('#064E3B', '#262626')
        .replaceAll('#50deb0', '#A1A1AA'),
  );
}
