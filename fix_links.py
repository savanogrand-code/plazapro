import re

with open('landing/index.html', 'r', encoding='utf-8') as f:
    content = f.read()

# Replace specific links
content = content.replace(
    '<a href="https://plazapro.shop/app" class="btn btn-secondary btn-sm" target="_blank" rel="noopener">Sign In</a>',
    '<a href="https://plazapro.shop/app/#/signin" class="btn btn-secondary btn-sm" target="_blank" rel="noopener">Sign In</a>'
)

content = content.replace(
    '<a href="https://plazapro.shop/app" class="btn btn-primary btn-sm" target="_blank" rel="noopener">\n          <svg',
    '<a href="https://plazapro.shop/app/#/signup" class="btn btn-primary btn-sm" target="_blank" rel="noopener">\n          <svg'
)

content = content.replace(
    '<a href="https://plazapro.shop/app" class="btn btn-primary btn-large" style="width: 100%;">Launch Web App</a>',
    '<a href="https://plazapro.shop/app/#/signin" class="btn btn-primary btn-large" style="width: 100%;">Launch Web App</a>'
)

content = content.replace(
    '<a href="https://plazapro.shop/app" class="btn btn-primary btn-large" target="_blank" rel="noopener">\n              Launch Web App',
    '<a href="https://plazapro.shop/app/#/signup" class="btn btn-primary btn-large" target="_blank" rel="noopener">\n              Launch Web App'
)

content = content.replace(
    '<a href="https://plazapro.shop/app" class="btn btn-primary" target="_blank" rel="noopener">Explore Hostels on Plaza</a>',
    '<a href="https://plazapro.shop/app/#/housing" class="btn btn-primary" target="_blank" rel="noopener">Explore Hostels on Plaza</a>'
)

content = content.replace(
    '<a href="https://plazapro.shop/app" class="btn btn-sm btn-primary" target="_blank" rel="noopener">Chat Caretaker</a>',
    '<a href="https://plazapro.shop/app/#/signin" class="btn btn-sm btn-primary" target="_blank" rel="noopener">Chat Caretaker</a>'
)

content = content.replace(
    '<a href="https://plazapro.shop/app" class="btn btn-primary" target="_blank" rel="noopener">Start Selling on Plaza</a>',
    '<a href="https://plazapro.shop/app/#/create-marketplace-listing" class="btn btn-primary" target="_blank" rel="noopener">Start Selling on Plaza</a>'
)

content = content.replace(
    '<a href="https://plazapro.shop/app" class="btn btn-sm btn-primary" target="_blank" rel="noopener">Make Offer</a>',
    '<a href="https://plazapro.shop/app/#/marketplace" class="btn btn-sm btn-primary" target="_blank" rel="noopener">Make Offer</a>'
)

content = content.replace(
    '<a href="https://plazapro.shop/app" class="btn btn-primary btn-large" target="_blank" rel="noopener">\n            Launch Web App',
    '<a href="https://plazapro.shop/app/#/signup" class="btn btn-primary btn-large" target="_blank" rel="noopener">\n            Launch Web App'
)

content = content.replace(
    '<li><a href="https://plazapro.shop/app" target="_blank" rel="noopener">Launch Web App</a></li>',
    '<li><a href="https://plazapro.shop/app/#/signin" target="_blank" rel=\"noopener\">Launch Web App</a></li>'
)

content = content.replace(
    '<li><a href="https://plazapro.shop/app" target="_blank" rel="noopener">Progressive Web App</a></li>',
    '<li><a href="https://plazapro.shop/app/#/home" target="_blank" rel=\"noopener\">Progressive Web App</a></li>'
)

content = content.replace(
    '<a href="https://plazapro.shop/app" class="btn btn-primary btn-large" style="width: 100%;" target="_blank" rel="noopener">Open in Browser (Instant)</a>',
    '<a href="https://plazapro.shop/app/#/home" class="btn btn-primary btn-large" style="width: 100%;" target="_blank" rel="noopener">Open in Browser (Instant)</a>'
)

with open('landing/index.html', 'w', encoding='utf-8') as f:
    f.write(content)

print("Replacement script complete")
