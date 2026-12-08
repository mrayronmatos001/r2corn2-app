enum AlertSeverity { info, warning }

/// Aviso temporário gerado pelo modo automático
/// (ex.: "Bomba pausada", "Trava térmica", "Modo noturno").
class AutomationAlert {
  const AutomationAlert({
    required this.title,
    required this.text,
    this.severity = AlertSeverity.info,
  });

  final String title;
  final String text;
  final AlertSeverity severity;
}
