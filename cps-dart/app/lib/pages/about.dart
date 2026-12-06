// Info und Impressum.
import 'package:material_ui/material_ui.dart';

import '../main.dart';
import '../state.dart';
import '../theme.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override
  Widget build(BuildContext context) => PageBody(children: [
        ClipRRect(borderRadius: BorderRadius.circular(22), child: Image.asset('assets/brand/banner.png', fit: BoxFit.fitWidth)),
        const SizedBox(height: 14),
        CardGrid(minWidth: 420, children: [
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const H2('Über'),
              const SizedBox(height: 8),
              const Dim(
                  'Der OpenN8-CPS ist eine Neuentwicklung von Die N8schicht für die quelloffene OpenGD77-Firmware (Kai Ludwig DG4KLU, '
                  'Roger Clark VK3KYY, Daniel F1RMB, Alex DL4LEX, Colin G4EML u. v. a.) im N8-Design: OpenN8.',
                  small: false),
              const SizedBox(height: 8),
              const Dim('Lizenz: OpenN8-CPS GPL-3.0, Firmware BSD-3 mit Zusatz. Nur für Amateurfunk und Bildungszwecke, keine kommerzielle Nutzung.', small: false),
              const SizedBox(height: 8),
              const Dim('Der AMBE-Codec ist urheberrechtlich geschützt und wird nicht mitgeliefert. DMR-IDs: FreeRadioID.net, '
                  'Die N8schicht und RadioID.net. Schriften: Inter und JetBrains Mono (SIL Open Font License).'),
              const SizedBox(height: 12),
              Text('Version $appVersion · Dart/Flutter', style: const TextStyle(fontWeight: FontWeight.w700)),
              const Text('github.com/dhartmann1979/OpenN8', style: TextStyle(fontFamily: N8.mono, fontSize: 12.5, color: N8.dim)),
            ]),
          ),
          const Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              H2('Impressum'),
              SizedBox(height: 8),
              Text('OpenN8 DMR Firmware – ein Projekt von Die N8schicht', style: TextStyle(fontWeight: FontWeight.w700)),
              SizedBox(height: 6),
              Dim('Angaben gemäß § 5 DDG und verantwortlich nach § 18 Abs. 2 MStV: Dennis Prohl\nE-Mail: info(at)auf-der-nachtschicht.de',
                  small: false),
              SizedBox(height: 8),
              Dim('Dieses Projekt ist privat und nicht-kommerziell. Für Inhalte externer Links sind ausschließlich deren Betreiber verantwortlich.'),
            ]),
          ),
        ]),
      ]);
}
