#!/usr/bin/env bash
# Hello: ./build.sh [test | snapshot <folder> | run | install] (the head of ../../build.sh)
cd "$(dirname "$0")" && exec ../../build.sh --name Hello --id hello --comment "An Ooidget app in Swift" "$@"
