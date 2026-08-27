import os
import re

files_to_fix = [
    r"lib/features/home/home_screen.dart",
    r"lib/features/housing/housing_screen.dart",
    r"lib/features/marketplace/screens/marketplace_feed.dart",
    r"lib/features/chat/chat_screen.dart",
    r"lib/features/profile/profile_screen.dart",
    r"lib/features/auth/screens/sign_in_screen.dart",
    r"lib/features/auth/screens/sign_up_screen.dart"
]

spacing_map = {
    '24': 'AppSpacing.xxl',
    '16': 'AppSpacing.lg',
    '12': 'AppSpacing.md',
    '8': 'AppSpacing.sm',
    '4': 'AppSpacing.xs',
    '32': 'AppSpacing.xxxl',
    '20': 'AppSpacing.xl',
}

colors_map = {
    'Colors.green': 'AppColors.success',
    'Colors.red': 'AppColors.error',
    'Colors.redAccent': 'AppColors.error',
    'Colors.orange': 'AppColors.warning',
    'Colors.blue': 'AppColors.info'
}

def replace_spacing(match):
    val = match.group(2)
    if val in spacing_map:
        return f"{match.group(1)}{spacing_map[val]}"
    return match.group(0)

def replace_symmetric(match):
    # Match group 1 is 'horizontal: ' or 'vertical: '
    # Match group 2 is the number
    # Match group 3 is ', ' or ''
    # Match group 4 is 'horizontal: ' or 'vertical: ' or None
    # Match group 5 is the number or None
    res = ""
    prefix = match.group(1)
    if prefix:
        res += prefix
        val1 = match.group(2)
        if val1 in spacing_map:
            res += spacing_map[val1]
        else:
            res += val1
        
        sep = match.group(3)
        if sep:
            res += sep
            prefix2 = match.group(4)
            if prefix2:
                res += prefix2
                val2 = match.group(5)
                if val2 in spacing_map:
                    res += spacing_map[val2]
                else:
                    res += val2
    return res

def process_file(filepath):
    abs_path = os.path.join(r"C:\Users\HP\Desktop\pk2\plazapro", filepath)
    if not os.path.exists(abs_path):
        print(f"File not found: {abs_path}")
        return
        
    with open(abs_path, 'r', encoding='utf-8') as f:
        content = f.read()

    # Add imports if missing
    import_spacing = "import 'package:plaza/core/theme/app_spacing.dart';"
    import_colors = "import 'package:plaza/core/theme/app_colors.dart';"
    
    # Actually, we can use absolute imports for simplicity since the app uses package:plaza/...
    # Let's check if they exist
    if 'app_spacing.dart' not in content:
        content = content.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\n" + import_spacing)
    if 'app_colors.dart' not in content:
        if 'app_spacing.dart' in content:
            content = content.replace("import 'package:plaza/core/theme/app_spacing.dart';", "import 'package:plaza/core/theme/app_spacing.dart';\n" + import_colors)
        else:
            content = content.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\n" + import_colors)

    # Regex replacements
    # 1. EdgeInsets.all(X)
    content = re.sub(r'(EdgeInsets\.all\()(\d+)', replace_spacing, content)
    
    # 2. EdgeInsets.symmetric(...)
    # This is a bit tricky, let's use a simpler approach
    for num, token in spacing_map.items():
        content = re.sub(rf'(EdgeInsets\.symmetric\([^)]*?(?:horizontal|vertical):\s*){num}(\s*[,)])', rf'\g<1>{token}\g<2>', content)
        content = re.sub(rf'(EdgeInsets\.symmetric\([^)]*?(?:horizontal|vertical):\s*){num}(\s*[,)])', rf'\g<1>{token}\g<2>', content) # Twice for both arguments

    # 3. EdgeInsets.only(...)
    for num, token in spacing_map.items():
        for side in ['left', 'right', 'top', 'bottom']:
            content = re.sub(rf'(EdgeInsets\.only\([^)]*?{side}:\s*){num}(\s*[,)])', rf'\g<1>{token}\g<2>', content)
            
    # 4. SizedBox(height: X) or SizedBox(width: X)
    for num, token in spacing_map.items():
        content = re.sub(rf'(SizedBox\((?:height|width):\s*){num}(\s*\))', rf'\g<1>{token}\g<2>', content)

    # 5. Colors replacement
    # Using negative lookahead to ensure we don't replace Colors.blue.shade100 or something similar
    for raw_color, token_color in colors_map.items():
        content = re.sub(rf'{raw_color}(?!\.)', token_color, content)

    with open(abs_path, 'w', encoding='utf-8') as f:
        f.write(content)
    print(f"Processed {filepath}")

for f in files_to_fix:
    process_file(f)
