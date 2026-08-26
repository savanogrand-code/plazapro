import os

with open('lib/shared/widgets/app_shell.dart', 'r', encoding='utf-8') as f:
    content = f.read()

if 'import \'package:flutter/foundation.dart\';' not in content:
    content = content.replace('import \'package:flutter/material.dart\';', 'import \'package:flutter/material.dart\';\nimport \'package:flutter/foundation.dart\';')

old_code = '''      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
          child: Container(
            height: 70,'''

new_code = '''      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: _buildBlur(
          child: Container(
            height: 70,'''

content = content.replace(old_code, new_code)

helper_method = '''  Widget _buildBlur({required Widget child}) {
    if (kIsWeb) return child;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
      child: child,
    );
  }

  Widget _buildNavItem('''

content = content.replace('  Widget _buildNavItem(', helper_method)

with open('lib/shared/widgets/app_shell.dart', 'w', encoding='utf-8') as f:
    f.write(content)
