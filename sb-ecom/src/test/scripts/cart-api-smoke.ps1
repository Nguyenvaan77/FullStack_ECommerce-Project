param([string]$BaseUrl = 'http://localhost:18080')
$ErrorActionPreference = 'Stop'
$Api = $BaseUrl.TrimEnd('/') + '/api'
function Assert-True($condition, $message) { if (-not $condition) { throw $message } }
function Expect-Status($status, $operation) {
    try { & $operation; throw "Expected HTTP $status" }
    catch {
        if ($null -eq $_.Exception.Response -or [int]$_.Exception.Response.StatusCode -ne $status) { throw }
    }
}
function Login($username, $password) {
    $session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
    $body = @{username=$username; password=$password} | ConvertTo-Json -Compress
    $null = Invoke-RestMethod -Method Post -Uri "$Api/auth/signin" -ContentType 'application/json' -Body $body -WebSession $session
    return $session
}

Expect-Status 401 { Invoke-RestMethod -Uri "$Api/cart" }
$user = Login 'user1' 'password1'
$other = Login 'seller1' 'password2'
$product = @(Invoke-RestMethod -Uri "$Api/public/products?pageSize=10" | Select-Object -ExpandProperty content)[0]
$id = $product.productId
Assert-True ($null -ne $id) 'Seed a product before running the cart API smoke test.'
$empty = Invoke-RestMethod -Uri "$Api/cart" -WebSession $user
Assert-True ($empty.products.Count -eq 0) 'Expected a fresh test user cart.'
$added = Invoke-RestMethod -Method Post -Uri "$Api/cart/items/$id" -ContentType 'application/json' -Body '{"quantity":1}' -WebSession $user
Assert-True ($added.products.Count -eq 1 -and $added.products[0].quantity -eq 1) 'Adding a product failed.'
$addedAgain = Invoke-RestMethod -Method Post -Uri "$Api/cart/items/$id" -ContentType 'application/json' -Body '{"quantity":1}' -WebSession $user
Assert-True ($addedAgain.products.Count -eq 1 -and $addedAgain.products[0].quantity -eq 2) 'Adding the same product should increase quantity.'
$updated = Invoke-RestMethod -Method Put -Uri "$Api/cart/items/$id" -ContentType 'application/json' -Body '{"quantity":3}' -WebSession $user
Assert-True ($updated.products[0].quantity -eq 3) 'Updating quantity failed.'
Expect-Status 400 { Invoke-RestMethod -Method Put -Uri "$Api/cart/items/$id" -ContentType 'application/json' -Body '{"quantity":999999}' -WebSession $user }
$otherCart = Invoke-RestMethod -Uri "$Api/cart" -WebSession $other
Assert-True ($otherCart.products.Count -eq 0) 'A different account must not see this cart.'
try {
    $null = Invoke-RestMethod -Uri "$Api/carts" -WebSession $user
    throw 'A normal user must not list all carts.'
} catch {
    if ($null -eq $_.Exception.Response -or [int]$_.Exception.Response.StatusCode -notin @(401, 403)) { throw }
}
$userAgain = Login 'user1' 'password1'
$reloaded = Invoke-RestMethod -Uri "$Api/cart" -WebSession $userAgain
Assert-True ($reloaded.products[0].quantity -eq 3) 'Cart should persist after a new login.'
$removed = Invoke-RestMethod -Method Delete -Uri "$Api/cart/items/$id" -WebSession $userAgain
Assert-True ($removed.products.Count -eq 0 -and $removed.totalPrice -eq 0) 'Removing a product failed.'
$final = Invoke-RestMethod -Uri "$Api/cart" -WebSession $userAgain
Assert-True ($final.products.Count -eq 0 -and $final.totalPrice -eq 0) 'Removal was not persisted.'
Write-Host 'Cart API smoke test passed.'
