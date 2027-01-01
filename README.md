# SPEED RUSH

SPEED RUSH é um projeto de jogo de corrida 3D para Android, desenvolvido em Godot 4.

## Base jogável inicial
- câmera de perseguição em terceira pessoa;
- carro do jogador com direção, aceleração, frenagem e nitro;
- tráfego adversário e colisões;
- pista com curvas suaves, guard-rails, árvores, montanhas, iluminação e neblina;
- HUD e controles táteis para celular.

## Compilação Android
Para executar no computador, instale o Godot 4.4, abra `godot/project.godot` e pressione **F5**. Para exportar manualmente para Android, instale os templates de exportação da mesma versão do Godot e configure o OpenJDK 17 e o Android SDK (Platform 35, Build Tools 35.0.0, NDK 23.2.8568313 e CMake 3.10.2.4988404) nas configurações de exportação do Godot. Depois, use o preset **Android** em **Projeto > Exportar**.

O workflow GitHub Actions em `.github/workflows/android.yml` instala e configura essas dependências automaticamente, valida o projeto e publica o APK exportado como artefato.

## Estado do projeto
Esta é uma base jogável inicial, não um produto final equivalente ao Asphalt 8. Modelos de veículos de alta fidelidade, efeitos avançados, menus de garagem/campeonato, áudio e otimização por dispositivo ainda são etapas de desenvolvimento.
