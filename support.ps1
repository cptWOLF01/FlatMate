param([Guid]$Id,[string]$Reply)
$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    if (!$Id) {
        docker compose exec -T db psql -U roomsync -d roomsync -c "SELECT id, created_at, topic, message FROM support_request WHERE status='Open' ORDER BY created_at"
    } else {
        if (!$Reply.Trim() -or $Reply.Length -gt 4000) { throw 'Provide 1–4000 characters.' }
        $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Reply))
        docker compose exec -T db psql -U roomsync -d roomsync -c "UPDATE support_request SET reply=convert_from(decode('$encoded','base64'),'UTF8'),status='Answered' WHERE id='$Id' AND status='Open' RETURNING id,status"
    }
    if ($LASTEXITCODE) { throw 'Support database unavailable.' }
} finally { Pop-Location }
