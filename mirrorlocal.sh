#!/bin/bash

 

CHEMIN_SRC="/var/cache/apt/archives"   # Répertoire d’origine contenant les paquets .deb
CHEMIN_SERV="/var/www/html/debian"     # Répertoire du serveur Web où seront copiés les paquets
FICHIER_HTML="$CHEMIN_SERV/deb.html"   # Chemin du fichier HTML généré

sudo mkdir -p "$CHEMIN_SERV"

sudo cp "$CHEMIN_SRC"/*.deb "$CHEMIN_SERV"/ 2>/dev/null

# Récupérer l’adresse IP locale de la machine
ADRESSE_IP=$(ip route get 1.1.1.1 2>/dev/null | awk '{print $7}')

# Utiliser localhost si aucune adresse IP n’a été trouvée
if [ -z "$ADRESSE_IP" ]; then
    ADRESSE_IP="localhost"
fi

# Génération de la page HTML
echo "<html>" > "$FICHIER_HTML"
echo "<head>" >> "$FICHIER_HTML"
echo "<meta charset=\"UTF-8\">" >> "$FICHIER_HTML"
echo "<title>Paquets debian</title>" >> "$FICHIER_HTML"
echo "</head>" >> "$FICHIER_HTML"
echo "<body>" >> "$FICHIER_HTML"

echo "<h1><i> PAQUETS DEBIAN </i></h1>" >> "$FICHIER_HTML"
echo "<p>Serveur local : <b>http://$ADRESSE_IP/debian/</b></p>" >> "$FICHIER_HTML"

echo "<ul>" >> "$FICHIER_HTML"

# Parcourir et afficher tous les fichiers .deb disponibles
for paquet in "$CHEMIN_SERV"/*.deb ; do
    nom_paquet=$(basename "$paquet")
    echo "<li><a href=\"$nom_paquet\" download=\"$nom_paquet\"> $nom_paquet </a></li>" >> "$FICHIER_HTML"
done

echo "</ul>" >> "$FICHIER_HTML"

echo "</body>" >> "$FICHIER_HTML"
echo "</html>" >> "$FICHIER_HTML"

echo "Le fichier HTML a été généré : $FICHIER_HTML"
echo "Lien local : http://localhost/debian/deb.html"
echo "Lien pour les autres machines : http://$ADRESSE_IP/debian/deb.html"
