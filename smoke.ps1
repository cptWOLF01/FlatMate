param([string]$base='http://127.0.0.1:8096')
$ErrorActionPreference='Stop'
function Send-RoomCommand($headers,$data){
 Invoke-RestMethod "$base/board" -Headers $headers -Method Post -ContentType application/json -Body ($data|ConvertTo-Json -Depth 8)
}
function New-TestRoommate($name){
 $auth=Invoke-RestMethod "$base/auth" -Method Post -ContentType application/json -Body (@{name=$name;email="$(New-Guid)@example.invalid";password="$(New-Guid)"}|ConvertTo-Json)
 @{Authorization="Bearer $($auth.token)"}
}
function Assert-RoomDenied($headers,$data){
 try { Send-RoomCommand $headers $data; throw "Unexpected success" }
 catch {if($_.Exception.Response.StatusCode.value__ -ne 400){throw}}
}
$a=New-TestRoommate 'Alex'
$b=New-TestRoommate 'Rahul'
$x=Send-RoomCommand $a @{action='create';title='Flat 302'}
$y=Send-RoomCommand $b @{action='join';code=$x.code}
$r=Send-RoomCommand $a @{action='need';title='Toothpaste';category='Bathroom';status='Low';version=2}
$id=$r.board.items[0].id
$claim=@{action='claim';id=$id;version=3}
$r=Send-RoomCommand $b $claim
Assert-RoomDenied $a $claim
$claim.version=4
Assert-RoomDenied $a $claim
$r=Send-RoomCommand $b @{action='buy';version=4;id=$id;date='2026-12-18';amount=11000;method='Cash';shares=@{($x.me)=5500;($y.me)=5500}}
if($r.board.items[0].status -ne 'In stock' -or $r.board.expenses[0].amount -ne 11000){throw 'Purchase failed'}
$r=Send-RoomCommand $a @{action='pay';id=$y.me;amount=5500;version=5}
$confirm=@{action='confirm';version=6;id=$r.board.payments[0].id}
Assert-RoomDenied $a $confirm
$r=Send-RoomCommand $b $confirm
if(!$r.board.payments[0].confirmed){throw 'Payment failed'}
$r=Send-RoomCommand $a @{action='task';title='Dishes';id=$x.me;days=1;date='2026-12-18';version=7}
$r=Send-RoomCommand $a @{action='done';id=$r.board.chores[0].id;version=8}
if($r.board.chores[0].owner -ne $y.me){throw 'Rotation failed'}
'All two-roommate checks passed'

$r=Send-RoomCommand $a @{action='guest';title='Priya';version=9}
$guest=$r.board.invites.psobject.Properties.Name | Select-Object -First 1
$code=$r.code+':'+$r.board.invites.$guest
$other=Invoke-RestMethod "$base/board" -Headers $b
if($other.board.invites.$guest){throw 'Private code leaked'}
Assert-RoomDenied $b @{action='guest';title='Extra';version=10}
$r=Send-RoomCommand $a @{action='bill';title='Flat';kind='Rent';date='2027-01-31';amount=100000;version=10}
$bill=$r.board.bills[0].id
$r=Send-RoomCommand $a @{action='paidBill';id=$bill;method='UPI';date='2027-01-31';amount=100000;shares=@{($x.me)=50000;($guest)=50000};version=11}
if($r.board.bills[0].due -ne '2027-02-28'){throw 'Rent rollover'}
$c=New-TestRoommate 'Priya'
$r=Send-RoomCommand $c @{action='join';code=$code}
if($r.me -ne $guest -or $r.board.expenses[0].shares.$guest -ne 50000 -or $r.board.people.psobject.Properties.Name.Count -ne 3){throw 'Guest balance did not carry over'}
$d=New-TestRoommate 'Replay'
Assert-RoomDenied $d @{action='join';code=$code}
'Personal invitation, access control, guest balance and monthly reminders passed'
$r=Send-RoomCommand $a @{action='need';title='Books';category='Other';status='Out';remaining=4;version=13}
$id=$r.board.items[0].id
$r=Send-RoomCommand $b @{action='claim';version=14;id=$id}
$buy=@{action='buy';version=15;id=$id;remaining=5;amount=5000;date='2026-12-18';method='Cash';receipt='dGVzdA==';shares=@{($x.me)=2500;($y.me)=2500}}
Assert-RoomDenied $b $buy
$buy.remaining=2
$r=Send-RoomCommand $b $buy
if($r.board.items[0].remaining -ne 2 -or $r.board.items[0].owner -ne ''){throw 'Partial purchase'}
$participant=Invoke-RestMethod "$base/board" -Headers $a
$other=Invoke-RestMethod "$base/board" -Headers $c
if(!$participant.board.expenses[0].receipt -or $other.board.expenses[0].receipt){throw 'Receipt visibility'}
$r=Send-RoomCommand $a @{action='claim';id=$id;version=16}
$buy.version=17
$r=Send-RoomCommand $a $buy
if($r.board.items[0].status -ne 'In stock' -or $r.board.items[0].remaining){throw 'Restock'}
$r=Send-RoomCommand $a @{action='profile';version=18;title='Alex Test';photo='dGVzdA=='}
if($r.board.photos.($x.me) -ne 'dGVzdA==' -or $r.name -ne 'Alex Test'){throw 'Profile'}
$t=Invoke-RestMethod "$base/support" -Method Post -ContentType application/json -Headers $a -Body '{"topic":"Test","message":"Integration test only"}'
if(!(Invoke-RestMethod "$base/support" -Headers $a) -or (Invoke-RestMethod "$base/support" -Headers $b)){throw 'Support request isolation'}
'Partial purchases, receipt privacy, profiles and support passed'
$r=Send-RoomCommand $a @{action='need';title='Notebooks';category='Other';status='Out';remaining=50;version=19}
$id=$r.board.items[0].id
$r=Send-RoomCommand $a @{action='claim';id=$id;quantity=2;version=20}
Assert-RoomDenied $b @{action='claim';id=$id;quantity=49;version=21}
$r=Send-RoomCommand $b @{action='claim';id=$id;quantity=0;version=21}
if($r.board.items[0].claims.($x.me) -ne 2 -or $r.board.items[0].claims.($y.me) -ne 48){throw 'Split claim failed'}
$buy.id=$id
$buy.version=22
$buy.remaining=3
Assert-RoomDenied $a $buy
$buy.remaining=2
$r=Send-RoomCommand $a $buy
if($r.board.items[0].remaining -ne 48 -or $r.board.items[0].claims.($y.me) -ne 48){throw 'Claim overwritten'}
'Direct quantities, separate reservations, claim all, overclaim protection passed'
$new=Send-RoomCommand $a @{action='create';title='Second home'}
if($new.houses.Count -ne 2 -or $new.board.items.Count -or $new.board.expenses.Count -or $new.board.photos.($new.me) -ne 'dGVzdA=='){throw 'New home isolation or photo failed'}
Assert-RoomDenied $b @{action='switch';code=$new.code}
Assert-RoomDenied $a @{action='need';title='Incorrect house';category='Other';status='Out';activeHouse=$x.code;version=1}
$joined=Send-RoomCommand $c @{action='join';code=$new.code}
if($joined.houses.Count -ne 2 -or $joined.me -eq $guest){throw 'New seat failed'}
$r=Send-RoomCommand $a @{action='profile';activeHouse=$new.code;version=2;photo='YWJj';title='Alex New'}
$back=Send-RoomCommand $a @{action='switch';code=$x.code}
if($back.board.photos.($x.me) -ne 'YWJj' -or $back.board.items.Count -eq 0 -or $back.board.title -ne 'Flat 302'){throw 'Switch back failed'}
$back=Send-RoomCommand $c @{action='switch';code=$x.code}
if($back.me -ne $guest -or ($back.board.expenses | Where-Object kind -eq Rent).shares.$guest -ne 50000){throw 'Guest identity failed'}
'Multi-house creation, joining, isolation, profile sync and guest identity passed'

