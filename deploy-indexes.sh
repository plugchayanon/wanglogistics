#!/bin/bash

echo "Deploying Firebase Firestore indexes..."

# Deploy Firestore indexes
firebase deploy --only firestore:indexes

echo "Firestore indexes deployment completed!"

# Show current indexes status
echo "Current indexes:"
firebase firestore:indexes