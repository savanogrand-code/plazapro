with open('landing/index.html', 'r', encoding='utf-8') as f:
    content = f.read()

content = content.replace(
    'href="https://plazapro.shop/app" class="btn btn-primary btn-sm" target="_blank"',
    'href="https://plazapro.shop/app/#/signup" class="btn btn-primary btn-sm" target="_blank"'
)

content = content.replace(
    'href="https://plazapro.shop/app" class="btn btn-primary btn-large" target="_blank"',
    'href="https://plazapro.shop/app/#/signup" class="btn btn-primary btn-large" target="_blank"'
)

with open('landing/index.html', 'w', encoding='utf-8') as f:
    f.write(content)
