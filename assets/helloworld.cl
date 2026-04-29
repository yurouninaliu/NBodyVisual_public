__kernel void HelloWorld(__global char* output) {
    __constant char* message = "Hello, World!";
    for (int i = 0; message[i] != '\0'; i++) {
        output[i] = message[i];
    }
    output[13] = '\0'; 
}