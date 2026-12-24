/// 세 자리마다 쉼표를 넣은 수(12,350).
String formatNumber(int n) =>
    '${n < 0 ? '-' : ''}${n.abs().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},')}';
