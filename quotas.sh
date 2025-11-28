#!/bin/bash

SUPER_ADMIN="root"

# Récupération des comptes du système
LISTE_UTILISATEURS=$(cut -d: -f1 /etc/passwd)
LISTE_GROUPES=$(cut -d: -f1 /etc/group)

# Valeurs limites /mnt/test (en Mo)
LIMITE_MOLLE_U=500
LIMITE_DURE_U=700

# Limites pour les groupes (en Mo)
LIMITE_MOLLE_G=5120      # 5 Go
LIMITE_DURE_G=7168       # 7 Go

# Limites d’inodes pour /mnt/data
INODE_MOLLE_U=1000
INODE_DURE_U=1500
INODE_MOLLE_G=2000
INODE_DURE_G=2500

# Dossiers et périphériques à monter
POINT_TEST="/mnt/test"
POINT_DATA="/mnt/data"
PERIPH_TEST="/dev/loop6p1"
PERIPH_DATA="/dev/loop6p2"

# Convertir Mo en blocs (1 bloc = 1K)
conversion_blocs()
{
    SL=$((LIMITE_MOLLE_U * 1024))
    HL=$((LIMITE_DURE_U * 1024))

    SL_GROUP=$((LIMITE_MOLLE_G * 1024))
    HL_GROUP=$((LIMITE_DURE_G * 1024))
}

# Création des répertoires de montage
init_montages()
{
    mkdir -p "$POINT_TEST"
    mkdir -p "$POINT_DATA"
}

# Ajout dans fstab si non présent
maj_fstab()
{
    if ! grep -qs "$PERIPH_TEST" /etc/fstab; then
        echo "$PERIPH_TEST $POINT_TEST ext4 defaults,usrquota,grpquota 0 0" >> /etc/fstab
    fi

    if ! grep -qs "$PERIPH_DATA" /etc/fstab; then
        echo "$PERIPH_DATA $POINT_DATA ext4 defaults,usrquota,grpquota 0 0" >> /etc/fstab
    fi

    # Mise à jour systemd après modification fstab
    systemctl daemon-reload
}

# Montage avec quotas actifs
monter_quotas()
{
    mount -o remount,usrquota,grpquota "$POINT_TEST"
    mount -o remount,usrquota,grpquota "$POINT_DATA"
}

# Activation et préparation des quotas
initialiser_quotas()
{
    # Désactiver temporairement quotas
    quotaoff "$POINT_TEST" "$POINT_DATA"

    # Vérification/Création des fichiers quota
    # -f pour forcer l'analyse
    quotacheck -cugf "$POINT_TEST"
    quotacheck -cugf "$POINT_DATA"

    # Activation quotas
    quotaon "$POINT_TEST"
    quotaon "$POINT_DATA"

    # Remontage avec options quota
    mount -o remount,usrquota,grpquota "$POINT_TEST"
    mount -o remount,usrquota,grpquota "$POINT_DATA"
}

# Application quotas pour chaque utilisateur
appliquer_quota_users()
{
    for utilisateur in $LISTE_UTILISATEURS; do
        setquota -u "$utilisateur" "$SL" "$HL" 0 0 "$POINT_TEST"
        setquota -u "$utilisateur" 0 0 "$INODE_MOLLE_U" "$INODE_DURE_U" "$POINT_DATA"
    done
}

# Application quotas pour chaque groupe
appliquer_quota_groupes()
{
    for groupe in $LISTE_GROUPES; do
        setquota -g "$groupe" "$SL_GROUP" "$HL_GROUP" 0 0 "$POINT_TEST"
        setquota -g "$groupe" 0 0 "$INODE_MOLLE_G" "$INODE_DURE_G" "$POINT_DATA"
    done
}

# Contrôle quotidien des dépassements
controle_journalier() 
{
    for utilisateur in $LISTE_UTILISATEURS; do
        block_used=$(quota -u "$utilisateur" "$POINT_TEST" | awk 'NR==3 {print $2}')
        block_soft=$(quota -u "$utilisateur" "$POINT_TEST" | awk 'NR==3 {print $3}')
        inode_used=$(quota -u "$utilisateur" "$POINT_DATA" | awk 'NR==4 {print $2}')
        inode_soft=$(quota -u "$utilisateur" "$POINT_DATA" | awk 'NR==4 {print $3}')

        # Dépassement du quota de blocs
        if [[ "$block_used" -ge "$block_soft" ]]; then
            echo "$utilisateur dépasse son quota disque ($block_used/$block_soft blocs)" | mail -s "ALERTE: Quota disque dépassé" "$utilisateur,$SUPER_ADMIN"
        fi

        # Dépassement du quota d’inodes
        if [[ "$inode_used" -ge "$inode_soft" ]]; then
            echo "$utilisateur dépasse son quota inodes ($inode_used/$inode_soft)" | mail -s "ALERTE: Quota inodes dépassé" "$utilisateur,$SUPER_ADMIN"
        fi
    done
}

# Planification du rapport hebdomadaire
configurer_rapport_cron()
{
    FICHIER_CRON="/etc/cron.d/quota_report"

    # Envoi des mails vers l’admin
    echo "MAILTO=$SUPER_ADMIN" > "$FICHIER_CRON"

    # Rapport dimanche à 08h00
    echo "0 8 * * 0 root repquota -a > /var/log/quota_weekly.txt" >> "$FICHIER_CRON"
    chmod 600 "$FICHIER_CRON"
    echo "Tâche cron installée : $FICHIER_CRON"
}

# Lancement des opérations
conversion_blocs
init_montages
maj_fstab
monter_quotas
initialiser_quotas
appliquer_quota_users
appliquer_quota_groupes
controle_journalier
configurer_rapport_cron

echo "TERMINÉ"
