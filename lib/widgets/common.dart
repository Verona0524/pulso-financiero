import 'package:material_ui/material_ui.dart';

import '../app_state.dart';

/// Aviso de error o carga en la parte de arriba de una lista.
class StatusBanner extends StatelessWidget {
  final AppState state;
  const StatusBanner({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    if (state.loading) return const LinearProgressIndicator();
    if (state.errors.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.errorContainer,
      margin: const EdgeInsets.all(12),
      child: ListTile(
        leading: Icon(Icons.cloud_off, color: scheme.onErrorContainer),
        title: Text(
            state.data.isEmpty
                ? 'No se pudieron descargar los datos'
                : 'Algunos datos no se actualizaron',
            style: TextStyle(color: scheme.onErrorContainer)),
        subtitle: Text(state.errors.join('\n'),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: scheme.onErrorContainer)),
        trailing: TextButton(
            onPressed: state.refresh, child: const Text('Reintentar')),
      ),
    );
  }
}

class SourceNote extends StatelessWidget {
  const SourceNote({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Fuente: Banco de Pagos Internacionales (BIS), datos oficiales de '
          'bancos centrales e institutos de estadística. Puede haber unos días '
          'de retraso frente al anuncio oficial.',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      );
}
