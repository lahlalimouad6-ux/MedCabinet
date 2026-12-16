@echo off
rem ======================================================================
rem  MediCabinet - lancement du backend (Windows)
rem  Force Java 21 pour cette fenetre uniquement, quel que soit le JAVA_HOME
rem  du systeme (un JDK 8 est aussi installe sur ce poste), et fait confiance
rem  au magasin de certificats Windows (antivirus Avast qui analyse le HTTPS).
rem  Usage : start-backend.cmd           profil dev (base reelle "medicabinet")
rem          start-backend.cmd smoke     profil smoke (base de TEST videe, pour smoke-test.mjs)
rem          start-backend.cmd prod      profil production
rem ======================================================================
setlocal
set "JDK21=C:\Program Files\Java\jdk-21.0.12.1"
if not exist "%JDK21%\bin\java.exe" (
  echo [ERREUR] JDK 21 introuvable dans "%JDK21%". Modifiez la variable JDK21 de ce script.
  exit /b 1
)
set "JAVA_HOME=%JDK21%"
set "PATH=%JDK21%\bin;%PATH%"
set "MAVEN_OPTS=-Djavax.net.ssl.trustStoreType=Windows-ROOT"
cd /d "%~dp0"
echo Java utilise :
java -version
echo.
set "PROFILE_ARG="
if not "%~1"=="" set "PROFILE_ARG=-Dspring-boot.run.profiles=%~1"
call "%~dp0mvnw.cmd" spring-boot:run %PROFILE_ARG%
endlocal
