@rem Gradle wrapper startup script
@echo off
set APP_HOME=%~dp0
set CLASSPATH=%APP_HOME%\gradle\wrapper\*
if defined JAVA_HOME (
    "%JAVA_HOME%\bin\java.exe" -classpath "%CLASSPATH%" org.gradle.wrapper.GradleWrapperMain %*
) else (
    java -classpath "%CLASSPATH%" org.gradle.wrapper.GradleWrapperMain %*
)
