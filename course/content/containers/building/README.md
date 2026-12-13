# 🎬 Building Container Images

## 💡 Preface

This module is part of a course on DevOps. </br>
Check out the [course introduction](../../../README.md) for more information </br>
This module is part of [chapter 6](../../../chapters/chapter-6-docker/README.md)

So far, we've seen what containers are and how they run. The creation phase is where things get really interesting, because you'll notice many familiar commands, bash steps we've followed in the previous Chapters to set up our Linux server, install tools, dependencies and preparing it for our web server. Then we had all the web server setup steps. Package setup steps, dependencies, web server install, configuration, systemd setup and more. </br>

To fully appreciate that complexity in the real world, in a production system you may have tens or even hundreds of web servers, so this complexity scales vastly. </br>

Take a moment to reflect on CI/CD and complexity of moving files from build to production. </br>

Much of this would disappear with containers once we build a portable image. </br>

In this module we'll take everything we've learned in previous chapters and create a container image from previous scripts and commands. </br>

This will help you translate the transition from process to container and what that involves. </br>

So we'll cover what an image is, what it looks like, how to create it and more importantly how to optimize it for security and performance. </br>

## What are container images

* In previous chapters we learned about fragile scripts, idempotency and how the outcome of a script is not guaranteed.
* Environments are vastly different from OS, packages, libraries, frameworks, and versions. Running scripts doesn't always result in an environment being in the exact expected state.
* Container images are created once, so scripts run once. You technically create a snapshot of the app, its dependencies, libraries, frameworks, and versions.
* This means as you run a container on different servers and in different environments, you end up with near-identical outcomes.

### The traditional "layered" approach (Chapters 1 - 5)

If you think about everything we did in Chapters 1 through 5, we were conceptually building our environment in "layers" over time. We started with a base OS, installed tools, installed a web server, configured it, and finally added our website code. 

In a traditional setup, these layers are just a sequence of bash commands executed on a live, mutable server:

```text
+-------------------------------------------------------------+
| Layer 1: Operating System (Ubuntu 22.04)                    | <-- OS installation
+-------------------------------------------------------------+
| Layer 2: Tooling & OS Libraries (curl, wget, etc.)          | <-- bash: apt-get install curl wget
+-------------------------------------------------------------+
| Layer 3: Web Server (NGINX)                                 | <-- bash: apt-get install nginx
+-------------------------------------------------------------+
| Layer 4: Application Config (nginx.conf, systemd setup)     | <-- bash: systemctl enable nginx
+-------------------------------------------------------------+
| Layer 5: Application Code (HTML, CSS, JS in /websites/)     | <-- bash: mkdir, nano /websites/...
+-------------------------------------------------------------+
```

The problem with this traditional approach is that the state is fragile. If `Layer 3` fails or is modified manually later, the server is left in an unknown state. 

### Translating to Container Image Layers

A container image takes these exact same conceptual steps but freezes them into **immutable, read-only filesystem layers**. Instead of running bash scripts against a live server, you declare these steps upfront, and the container engine builds them one by one into an image. 

You can see an example of this in the [Dockerfile from our Introduction module](../introduction/Dockerfile).

Each step you define in a `Dockerfile` creates a permanent snapshot (a layer), which stacks together to form the final container image. If you run a container from this image, you get the exact same outcome every single time, regardless of what host server it runs on.

### Filesystem layers

Under the hood, container engines use a <b>Union filesystem</b> to make this layer stacking work efficiently. Think of each layer as a clear transparency sheet with a few drawings on it. When you stack them all together and look from the top down, they appear as a single, unified picture. </br>

If multiple images share the same bottom layers (like the base OS or common dependencies), the container engine only stores them on your disk once, sharing those 'sheets' across different applications. </br>

Although not technically identical, you can think of this as having `C:\Windows` in Windows as one "layer". Then your application in a `Program Files` folder on top as another layer. Containers then re-use the `C:\Windows` layer and only store that once.

Once an image is built, these stacked layers are completely read-only, ensuring that your application's starting state never mutates.


## Writing our first `Dockerfile`

Before we can create our first container, we need to understand the syntax of the container image file or `Dockerfile`. 

As shown in our example file previously, images are defined as "instructions" and "content".

The instruction is "what" you want and the content is the "how"

### Common `Dockerfile` instructions

| Instruction | Description |
| :--- | :--- |
| `FROM` | Sets the base image to build from. The starting point. Generally this is the operating system or some existing image to start from. |
| `ARG` | Defines variables that can only be passed at build-time (unlike `ENV`, they don't persist in the final image). I look at these as build parameters. |
| `ENV` | Sets persistent environment variables inside the container. These will stay inside the final image. |
| `RUN` | Executes a shell command during the build process (to install stuff). These would be commands we ran on our server using SSH. |
| `WORKDIR` | Sets the working directory inside the container for subsequent commands. Similar to `$PWD` we've seen during scripting. |
| `COPY` | Copies files or directories from your host machine into the container. Used to add our files to the image. |
| `ADD` | Similar to `COPY`, but can also extract local tar files and fetch files from URLs. |
| `EXPOSE` | Documents which ports the container intends to listen on at runtime. Like `8080` |
| `USER` | Sets the username to use when running the rest of the build and the container itself. We would switch users from `root` to an unprivileged one. |
| `CMD` | Provides the default command to run when the container starts. Can be overridden from the CLI. |
| `ENTRYPOINT` | Sets the main executable for the container. Often paired with `CMD` to provide default arguments. |
| `VOLUME` | Creates a mount point to persist data outside the container's lifecycle. |

Don't be too overwhelmed by these instructions, it becomes muscle memory after practice. <br/>

### Writing our `Dockerfile` step-by-step

We'll be containerizing our website from previous chapters </br>

* <b>Step 1:</b> Firstly, We'll need a terminal in our server, and we'll need to set our working directory to the location of our `my-website` repo.

  ```bash
  cd ~/gitrepos/my-website

  ls -la 

  ls -la src
  ```

  Our website code is in `src` which is what we will be placing in the container image. </br>

* <b>Step 2:</b> Next up, we'll be creating our first `Dockerfile` step by step. You can refer to our [existing](../building/Dockerfile) file where I have the final file. </br>

    * The command to build a container image is `docker build`
    * When we were building our scripts during our Introduction to scripting module, we ran our script often. We followed an iterative process of running after every change.
    * Let's review `docker build --help` 
    * Now we start building with `docker build . -t my-website:v1`

Few things to note during the demo:

* We'll need a `config` folder in our `my-website` repository that holds our website configuration
* `USER` in the container is `root`, so `sudo` is not needed
* Build slowly, layer by layer
* Notice every distinct layer.
* Layers are built once and cached if they don't change, so they build faster second time. 
* Notice that the bash scripts in our `scripts/infra` directory will change as we don't need to set up certain components on our web server anymore. They will be contained in the image.

To test our custom image:

```shell
docker run -it -p 80:80 my-website:v1
```

### Layer caching and optimizing builds

A few observations came out after going through the build process. </br>
Firstly, each block or layer in our file gets cached upon build. </br>

Secondly, we should use this to our advantage to speed up build time. </br>
Always place things that do not change often higher up in the file so that it can take advantage of being cached. Keep things that change often lower down in the file so that it does not invalidate the above layers. 

We generally follow the technique:

1. OS Base first
2. OS dependencies
3. Tools that don't change
4. Add our files that may change
5. Add optional config that may change more often

Keep in mind, that configuration for environment is mostly mounted into the container at runtime so it's discouraged to add those configuration files to the container image. </br>
When a configuration file for the Production environment changes, we don't want to rebuild the entire image again. </br>

In our case, `nginx.conf` does not change between a local, development, or production environment, so it can be treated as source code. </br>

### Using smaller images

Lastly, we can also optimize our image by choosing a smaller image. </br>
We can see what images we have on our machine using the `docker images --help` command

For example:

```shell
docker images ubuntu
                                                              i Info →   U  In Use
IMAGE           ID             DISK USAGE   CONTENT SIZE   EXTRA
ubuntu:24.04    65ae7a6f3544       78.1MB             0B    U   
ubuntu:latest   65ae7a6f3544       78.1MB             0B    U 
```

Our custom image:

```shell
docker images my-website
                                                                                                                                                                           i Info →   U  In Use
IMAGE           ID             DISK USAGE   CONTENT SIZE   EXTRA
my-website:v1   dab1be31be7e        272MB             0B    U 
```

Notice the command takes `[REPOSITORY[:TAG]]`
This is how the final image name is formatted. We'll discuss image names and tags in the next section. </br>

As you can see above, our website image is `272MB` in size. Using smaller images can help not only reduce the overall image size, but also reduce the attack surface. The less software in the image, the less possible vulnerabilities that may exist in that image. </br> That is what is meant by attack surface. </br>

Next, we'll demo what an Alpine Linux version of this image may look like. 
I'll leave the `Dockerfile`'s in the links below so you can reference both

* Our original [Ubuntu image](./Dockerfile)
* Smaller [Alpine image](./alpine.Dockerfile)

## Tagging Images

As we saw earlier with the `docker build -t my-website:v1` command, we use the `-t` flag to assign a name and a tag to our image. This follows the `REPOSITORY:TAG` format.

* <b>REPOSITORY</b>: The repository name (e.g., `my-website`) groups related images. In practice, this is often a full path containing the registry URL, a namespace (or organization/folder), and the image name, separated by `/`. <br>
  For example:
  * GitHub Container Registry 👉🏼  `ghcr.io/marcel-dempers/my-website`
  * Docker Hub 👉🏼  `docker.io/marcel-dempers/my-website`
  * <b>Default Registry</b>: As a side note, if you provide just an image name like `my-website` when building or running, Docker defaults to using Docker Hub (`docker.io`).
* <b>TAG</b>: The tag (e.g., `v1`) identifies a specific version or variant of that image. We'll cover more about tags below

We can tag our image when building or use the `docker tag` command:

```shell
docker build . -t ghcr.io/marcel-dempers/my-website:v1
```

### Types of Tags

### Latest

If you omit a tag, the engine defaults to `latest`. While convenient for local testing, relying on `latest` in production is risky because it constantly overwrites. Using explicit versions like `v1` or `v2` is much safer.

### Semantic Versions

Semantic Versioning (SemVer) uses a major.minor.patch format, e.g., my-website:1.4.2. <br>
The major number (1) increments for breaking changes.
The minor number (4) for backward-compatible features
The patch number (2) for bug fixes. 

This makes your version history readable at a glance and lets you pin with as much or as little precision as you need, from an exact release (1.4.2) down to a whole major line (1), giving you predictable behavior with the flexibility to choose your update cadence.

### Git commit hashes

Using your source code's Git commit hash (e.g., `my-website:a1b2c3d`) as the image tag is a highly recommended practice. <br> 
This creates a direct link between your container image and the exact code that built it, making debugging and rollbacks incredibly precise.

## Pushing Images

Once an image is built and tagged, you can add your image to a registry using the `docker push <image>:<tag>` command.

<b>The OCI Standard</b>: It is worth noting that the image you just built isn't strictly a "Docker" image. <br>
It's an OCI (Open Container Initiative) compliant image. This open standard ensures that the image you build can be run by other container engines (like Podman or containerd) and natively by Kubernetes without being locked into Docker.

### Pushing to a Container Registry

We've built and tagged our image. <br>
In our Chapter on CI/CD, we learned that a CI pipeline produces an artifact that can be deployed. <br>
In that Chapter, our artifact was simply a package containing our Website files. <br>
In this Chapter, the artifact will be a container image. <br>

In our CI/CD Chapter we also discussed that an artifact gets pushed to some artifact storage. <br>
To simplify our solution, we used a folder on our Virtual Server. <br>

In this Chapter, we can use a Container Registry. We can use GitHub since we already use GitHub for our code and our CI/CD pipeline. <br>


**Step 1: Accessing a Container Registry**

A container registry stores and shares container images. When we ran containers earlier, we pulled images from registries. By default, Docker uses Docker Hub, but there are many registries to choose from. <br>

We'll use the GitHub Container Registry (GHCR) as we already have a GitHub account, and it's free to use for our personal images.

**Step 2: Creating a Personal Access Token**

To push images to GHCR, we need to authenticate with a Personal Access Token (PAT). <br>
Let's create a classic PAT, we'll walk through this in the video. </br>

Note: GHCR only supports classic PATs at this time. <br>
Your token needs the `write:packages` scope to push images and `read:packages` to pull.

We will keep this token for the next step, and we can also use it for our CI/CD in an upcoming module. 

**Step 3: Authenticating with the Registry**

```shell
docker login ghcr.io
```

Docker will prompt for your username and password. Enter your GitHub username, and use your PAT as the password.

**Step 4: Tagging our image for GHCR**

We have already tagged our image when we built it, therefore it's ready to be pushed.

**Step 5: Pushing to the Registry**

```shell
docker push ghcr.io/marcel-dempers/my-website:v1
```

Docker uploads the image layers to GHCR. <br>
You should now see the package listed under your repository's Packages tab. <br>
By default, the package is private, which is what we want for a personal website image. <br>

As the package is private, pulling it requires authentication with a token that has read access. <br>
This is where we will need `docker login` in your CI/CD pipeline to cover this. </br>

This manual push will become a pipeline step when we cover CI/CD for containers in an upcoming module.

## Key Takeaways

* Faster provisioning
  * Containers allow us to move "time spent" from the runtime phase (VM Creation) and move it to CI (Container Image Creation)
  * This means much faster server provisioning
  * Less configuration management (Less for Vagrant\Ansible to do!)
* Decouple compute from applications
  * Our VM Server only provides a container runtime & hardware
  * We don't need to install many things on our server anymore
  * Our server just runs containers