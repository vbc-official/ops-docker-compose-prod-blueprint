<#
.SYNOPSIS
PowerShell runner for standalone skill repository ops-docker-compose-prod-blueprint.
#>
[CmdletBinding()]
param(
    [ValidateSet('Info', 'Checklist', 'Template', 'Validate', 'InstallLocal')]
    [string]$Mode = 'Info',
    [string]$Path = '',
    [string]$TargetDir = '.agents/skills/ops-docker-compose-prod-blueprint'
)

$ErrorActionPreference = 'Stop'
$SkillId = '429'
$SkillSlug = 'ops-docker-compose-prod-blueprint'
$RepoUrl = 'https://github.com/vbc-official/ops-docker-compose-prod-blueprint.git'

$RequiredInputs = @(
    @{ Field = 'Ngôn ngữ và Stack ứng dụng'; Detail = 'Node.js, Python, Go hoặc PHP kèm các dịch vụ phụ thuộc (PostgreSQL, Redis, Worker).' },
    @{ Field = 'Tài nguyên VPS khả dụng'; Detail = 'Tổng số vCPU, dung lượng RAM và dung lượng ổ đĩa để chia hạn mức (deploy.resources.limits).' },
    @{ Field = 'Chính sách lưu trữ dữ liệu'; Detail = 'Đường dẫn bind mount hoặc named volume cho dữ liệu bền vững (DB, uploads).' },
    @{ Field = 'Endpoint kiểm tra sức khỏe'; Detail = 'Đường dẫn HTTP (ví dụ /healthz) hoặc lệnh CLI để khai báo healthcheck.' }
)
$Checklist = @(
    'Dockerfile Multi-stage đã loại bỏ devDependencies và chạy dưới user non-root.',
    'Tệp .dockerignore loại trừ node_modules, .git, .env, logs.',
    'Tệp docker-compose.yml có đủ healthcheck, depends_on service_healthy, logging max-size/max-file và giới hạn tài nguyên.',
    'Toàn bộ container đạt trạng thái Up (healthy) và không phơi bày cổng DB ra 0.0.0.0.'
)

switch ($Mode) {
    'Info' {
        [PSCustomObject]@{
            Id = $SkillId
            Slug = $SkillSlug
            Title = 'Thiết kế Docker Compose chuẩn Production (Healthcheck, Non-root, Log rotate)'
            Category = 'Hạ tầng Cloud, VPS, DevOps & SecOps'
            RequiredInputs = $RequiredInputs.Count
            ChecklistItems = $Checklist.Count
            CloneCommand = "git clone $RepoUrl $TargetDir"
        } | Format-List
    }
    'Checklist' {
        for ($i = 0; $i -lt $Checklist.Count; $i++) {
            Write-Output ("{0}. [ ] {1}" -f ($i + 1), $Checklist[$i])
        }
    }
    'Template' {
        $outPath = if ($Path) { $Path } else { "$SkillSlug-input.json" }
        $tpl = [ordered]@{}
        foreach ($item in $RequiredInputs) { $tpl[$item.Field] = '' }
        $tpl | ConvertTo-Json -Depth 4 | Set-Content -Path $outPath -Encoding UTF8
        Write-Output "Created template at $outPath"
    }
    'Validate' {
        if (-not $Path -or -not (Test-Path $Path)) { throw "Provide an existing JSON file via -Path." }
        $payload = Get-Content -Path $Path -Raw -Encoding UTF8 | ConvertFrom-Json
        $missing = @()
        $present = @()
        foreach ($item in $RequiredInputs) {
            $f = $item.Field
            $val = $payload.$f
            if ($null -eq $val -or [string]::IsNullOrWhiteSpace([string]$val)) { $missing += $f } else { $present += $f }
        }
        [PSCustomObject]@{ Skill = $SkillSlug; Ready = ($missing.Count -eq 0); Present = $present; Missing = $missing } | ConvertTo-Json -Depth 4
        if ($missing.Count -gt 0) { exit 2 }
    }
    'InstallLocal' {
        git clone $RepoUrl $TargetDir
    }
}
