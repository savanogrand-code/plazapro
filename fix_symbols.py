import re

with open('lib/features/home/home_screen.dart', 'r', encoding='utf-8', errors='ignore') as f:
    lines = f.readlines()

new_lines = []
for line in lines:
    if "NumberFormat.currency(symbol:" in line:
        new_lines.append("    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);\n")
    elif "deliveryTime} delivery" in line:
        new_lines.append("          subtitle: Text('${chef.specialty} • ${chef.deliveryTime} delivery', style: TextStyle(color: plaza.textSecondary, fontSize: 11)),\n")
    else:
        new_lines.append(line)

with open('lib/features/home/home_screen.dart', 'w', encoding='utf-8') as f:
    f.writelines(new_lines)
