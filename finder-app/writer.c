#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <syslog.h>
#include <string.h>

int truncate_filename(char *path, char *file_name) {

    char *last_slash = strrchr(path, '/');

    if (last_slash != NULL) {

        strcpy(file_name, last_slash + 1);


        *last_slash = '\0';
        
        return 0; 
    } else {

        strcpy(file_name, path); 
        return 1; 
    }
}

int main(int argc, char *argv[]) {
    
    openlog("Writer_utility", LOG_PID | LOG_CONS, LOG_USER);
    struct stat stats;
    char file_name[20];
    char path[50];

    if(argc < 3){

        printf("Usage: %s <filename>  <string>\n", argv[0]);
        syslog(LOG_ERR, "The number of args are less than 3");
        closelog();
        return 1; // Exit with error
    }

    strcpy(path, argv[1]);
    if(truncate_filename(path, file_name) == 1){
        printf("only file is passed\n");
    }

    if (stat(path, &stats) == 0) {
        if (S_ISDIR(stats.st_mode)) {
            printf("Directory exists.\n");
        } else {
            printf("Path exists, but it's a file, not a directory.\n");
        }
    } else {
        printf("Directory does not exist.\n");
        syslog(LOG_ERR, "Directory does not exist.");
        closelog();
        return 1; // Exit with error
    }


    FILE *myFile = fopen(argv[1], "w");

    if (myFile == NULL) {
        printf("Error: Could not open or create file!\n");
        syslog(LOG_ERR, "Error: Could not open or create file!");
        closelog();
        return 1; // Exit with error
    }

    syslog(LOG_INFO,"Writing %s to %s",argv[2],file_name);
    // Use the file
    fprintf(myFile,"%s",argv[2]);

    // Always close what you open
    fclose(myFile);
    syslog(LOG_INFO, "Utility started successfully.");
    closelog();
    return 0;

}