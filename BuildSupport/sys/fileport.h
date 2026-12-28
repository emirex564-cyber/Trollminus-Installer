#ifndef TROLLMINUS_FILEPORT_H
#define TROLLMINUS_FILEPORT_H

#include <mach/mach.h>

typedef mach_port_t fileport_t;

int fileport_makeport(int fd, fileport_t *port);
int fileport_makefd(fileport_t port);

#endif
