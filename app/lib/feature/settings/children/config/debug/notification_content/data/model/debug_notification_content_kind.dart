enum DebugNotificationContentKind({
  required final String wireName,
  required final String label,
  required final int stepCount,
}) {
  eew(wireName: 'EEW', label: '緊急地震速報', stepCount: 5),
  earthquake(wireName: 'EARTHQUAKE', label: '地震情報', stepCount: 1),
}
