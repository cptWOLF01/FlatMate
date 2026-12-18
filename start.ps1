$ErrorActionPreference='Stop'
Push-Location "$PSScriptRoot/server"
try {
 if(!$env:DB_URL){$env:DB_URL='jdbc:h2:file:./data/local'}
 java -jar target/roomsync-1.jar "--spring.web.resources.static-locations=file:../mobile/build/web/"
} finally {Pop-Location}
