# 내 PC에서 서버로 파일을 올리고 설치까지 실행합니다.
param(
  [Parameter(Mandatory)][ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$Ip,
  [Parameter(Mandatory)][string]$Key,
  [ValidatePattern('^$|^([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z0-9-]{2,}$')][string]$Domain = ''
)
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Key)) { throw "키 파일이 없습니다: $Key" }
$root = Split-Path $PSScriptRoot -Parent
$server = "ubuntu@$Ip"
function Assert-Ok($step) { if ($LASTEXITCODE -ne 0) { throw "$step 단계에서 실패했습니다." } }

ssh -i $Key $server 'rm -rf ~/chakhan-upload && mkdir ~/chakhan-upload'
Assert-Ok '서버 접속'
# .env 같은 비밀 파일이 섞이지 않도록 필요한 파일만 올립니다.
scp -i $Key -r "$root\index.html" "$root\server.py" "$root\requirements.txt" "$root\schema.sql" "$root\deploy" "${server}:chakhan-upload/"
Assert-Ok '파일 업로드'
ssh -i $Key $server "sudo bash ~/chakhan-upload/deploy/setup.sh $Domain"
Assert-Ok '설치'
