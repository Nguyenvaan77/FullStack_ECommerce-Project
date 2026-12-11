<#
.SYNOPSIS
Creates sample categories, seller products, and a customer address through the API.
.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\sb-ecom\scripts\seed-demo-data.ps1
.EXAMPLE
  .\sb-ecom\scripts\seed-demo-data.ps1 -BaseUrl http://localhost:8080 -AdminPassword 'your-password' -SellerPassword 'your-password' -UserPassword 'your-password'
.NOTES
Start the backend first. Defaults are development accounts from WebSecurityConfig.
Existing records are left unchanged. This script is for a development database.
#>
[CmdletBinding()]
param(
    [string]$BaseUrl = 'http://localhost:8080',
    [string]$AdminUsername = 'admin',
    [string]$AdminPassword = 'adminPass',
    [string]$SellerUsername = 'seller1',
    [string]$SellerPassword = 'password2',
    [string]$UserUsername = 'user1',
    [string]$UserPassword = 'password1'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ApiBase = $BaseUrl.TrimEnd('/') + '/api'

function New-AuthenticatedSession {
    param([string]$Username, [string]$Password)
    $session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $body = @{ username = $Username; password = $Password } | ConvertTo-Json -Compress
    try {
        $null = Invoke-RestMethod -Method Post -Uri "$ApiBase/auth/signin" `
            -ContentType 'application/json' -Body $body -WebSession $session
    } catch {
        throw "Login failed for '$Username'. Check the backend URL and account credentials."
    }
    return $session
}

function Get-AllPages {
    param([string]$Path, $Session, [switch]$AllowNoCategories)
    $pageNumber = 0
    $items = @()
    do {
        $uri = "$ApiBase${Path}?pageNumber=$pageNumber&pageSize=100"
        try {
            if ($null -eq $Session) {
                $page = Invoke-RestMethod -Uri $uri
            } else {
                $page = Invoke-RestMethod -Uri $uri -WebSession $Session
            }
        } catch {
            $response = $_.Exception.Response
            $statusCode = if ($null -ne $response) { [int]$response.StatusCode } else { 0 }
            $errorBody = if ($null -ne $_.ErrorDetails) { $_.ErrorDetails.Message } else { '' }
            if ([string]::IsNullOrEmpty($errorBody) -and $null -ne $response) {
                try {
                    $reader = New-Object System.IO.StreamReader($response.GetResponseStream())
                    $errorBody = $reader.ReadToEnd()
                    $reader.Dispose()
                } catch { }
            }
            if ($AllowNoCategories -and $pageNumber -eq 0 -and $statusCode -eq 400 -and
                $errorBody -match 'No category created till now') {
                return @()
            }
            throw "Unable to fetch $Path (HTTP $statusCode). $errorBody"
        }
        $items += @($page.content)
        $pageNumber++
    } while (-not $page.lastPage)
    return $items
}

$adminSession = New-AuthenticatedSession $AdminUsername $AdminPassword
$sellerSession = New-AuthenticatedSession $SellerUsername $SellerPassword
$userSession = New-AuthenticatedSession $UserUsername $UserPassword

$categories = @(Get-AllPages -Path '/public/categories' -Session $null -AllowNoCategories)
$categoryIds = @{}
foreach ($name in @('Electronics', 'Fashion', 'Home & Living')) {
    $existing = @($categories | Where-Object { $_.categoryName -eq $name })
    if ($existing.Count -gt 0) {
        $categoryIds[$name] = $existing[0].categoryId
        Write-Host "Category exists: $name"
    } else {
        $body = @{ categoryName = $name } | ConvertTo-Json -Compress
        $created = Invoke-RestMethod -Method Post -Uri "$ApiBase/admin/categories" `
            -ContentType 'application/json' -Body $body -WebSession $adminSession
        $categoryIds[$name] = $created.categoryId
        Write-Host "Created category: $name (ID $($created.categoryId))"
    }
}

$products = @(
    @{ category='Electronics'; productName='Wireless Bluetooth Headphones'; description='Comfortable wireless headphones with clear sound and long battery life.'; quantity=25; price=49.99; discount=10 },
    @{ category='Electronics'; productName='Portable Bluetooth Speaker'; description='Compact wireless speaker for listening to music at home or outdoors.'; quantity=30; price=39.99; discount=5 },
    @{ category='Electronics'; productName='Wireless Computer Mouse'; description='Ergonomic wireless mouse suitable for everyday work and study.'; quantity=40; price=19.99; discount=0 },
    @{ category='Fashion'; productName='Classic Cotton T-Shirt'; description='Soft cotton T-shirt with a comfortable fit for everyday wear.'; quantity=50; price=24.99; discount=10 },
    @{ category='Home & Living'; productName='Stainless Steel Water Bottle'; description='Reusable stainless steel bottle designed for daily hydration.'; quantity=35; price=29.99; discount=15 }
)
$sellerProducts = @(Get-AllPages -Path '/seller/products' -Session $sellerSession)
$allProducts = @(Get-AllPages -Path '/public/products' -Session $null)
foreach ($product in $products) {
    $name = $product.productName
    $owned = @($sellerProducts | Where-Object { $_.productName -ceq $name })
    if ($owned.Count -gt 0) {
        Write-Host "Seller product exists: $name (ID $($owned[0].productId))"
        continue
    }
    $sameName = @($allProducts | Where-Object { $_.productName -ceq $name })
    if ($sameName.Count -gt 0) {
        Write-Warning "A product named '$name' already exists but is not owned by $SellerUsername. Skipping; no existing record was changed."
        continue
    }
    $categoryId = $categoryIds[$product.category]
    $body = @{
        productName = $name; description = $product.description; quantity = $product.quantity
        price = $product.price; discount = $product.discount; specialPrice = 0
    } | ConvertTo-Json -Compress
    $created = Invoke-RestMethod -Method Post -Uri "$ApiBase/seller/categories/$categoryId/product" `
        -ContentType 'application/json' -Body $body -WebSession $sellerSession
    Write-Host "Created seller product: $name (ID $($created.productId))"
}

$sampleAddress = @{
    street = '123 Nguyen Trai'; buildingName = 'Example Building'; city = 'Ho Chi Minh City'
    state = 'Ho Chi Minh'; country = 'VN'; pincode = '700000'
}
$addressResponse = Invoke-RestMethod -Uri "$ApiBase/users/addresses" -WebSession $userSession
$addresses = @(foreach ($address in $addressResponse) {
    if ($null -ne $address) { $address }
})
$existingAddress = @($addresses | Where-Object {
    $_.street -eq $sampleAddress.street -and $_.buildingName -eq $sampleAddress.buildingName -and
    $_.city -eq $sampleAddress.city -and $_.state -eq $sampleAddress.state -and
    $_.country -eq $sampleAddress.country -and $_.pincode -eq $sampleAddress.pincode
})
if ($existingAddress.Count -gt 0) {
    Write-Host "Customer address exists (ID $($existingAddress[0].addressId))"
} else {
    $body = $sampleAddress | ConvertTo-Json -Compress
    $created = Invoke-RestMethod -Method Post -Uri "$ApiBase/addresses" `
        -ContentType 'application/json' -Body $body -WebSession $userSession
    Write-Host "Created customer address (ID $($created.addressId))"
}

Write-Host 'Demo data seed completed. Existing records were not updated.'
