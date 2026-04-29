module app_gui;

import app_support;
import std.conv : to;
import std.stdio;

import gtk.Main;
import gtk.MainWindow;
import gtk.Widget;
import gtk.Button;
import gtk.Grid;
import gtk.Label;
import gtk.Entry;
import gtk.SizeGroup;

import gtk.ComboBoxText;

struct PlanetWidgets {
    int index;
    Label header;
    Label axisLabel;
    Label eccLabel;
    Label incLabel;
    Label trueLabel;
    Label raanLabel;
    Label argLabel;
    Label massLabel;
    Entry axisEntry;
    Entry eccEntry;
    Entry incEntry;
    Entry trueEntry;
    Entry raanEntry;
    Entry argEntry;
    Entry massEntry;
    ComboBoxText textureCombo;
    Button deleteBtn;
    Widget[] widgets;
    bool deleted = false;
}

struct RockWidgets {
    int index;
    Label header;
    Label innerLabel;
    Label outerLabel;
    Label incLabel;
    Label countLabel;
    Label sizeLabel;
    Entry innerEntry;
    Entry outerEntry;
    Entry incEntry;
    Entry countEntry;
    Entry sizeEntry;
    Button deleteBtn;
    Widget[] widgets;
    bool deleted = false;
}

bool setupSettingsWindow(SimulationSettings settings,
                         string[] args,
                         float metersPerAu,
                         float degToRad,
                         float earthMassKg) {
    bool gtkAvailable = false;

    try {
        Main.init(args);
        gtkAvailable = true;
        auto win = new MainWindow("Adjust simulation settings");
        win.setDefaultSize(640, 260);
        win.setDeletable(false);
        win.setResizable(false);
        win.setSizeRequest(640, 260);

        auto grid = new Grid();
        grid.setRowSpacing(6);
        grid.setColumnSpacing(10);
        grid.setRowHomogeneous(false);
        grid.setColumnHomogeneous(false);
        grid.setMarginStart(12);
        grid.setMarginEnd(12);
        grid.setMarginTop(10);
        grid.setMarginBottom(10);
        win.add(grid);
        int row = 0;

        auto deleteButtonGroup = new SizeGroup(SizeGroupMode.HORIZONTAL);

        PlanetWidgets[] planetWidgets;
        RockWidgets[] rockWidgets;

        auto hidePlanetWidgets = (ref PlanetWidgets planet) {
            foreach (widget; planet.widgets) {
                grid.remove(widget);
                widget.hide();
                widget.setSensitive(false);
            }
            planet.deleted = true;
        };


        auto rebuildSettingsFromUI = () {
            float[] newSemiMajorAxes;
            float[] newEccentricities;
            float[] newInclinations;
            float[] newTrueAnomalies;
            float[] newRaans;
            float[] newArgPeriapsis;
            float[] newMasses;
            string[] newPlanetTextures;
            float[] newRockInnerAu;
            float[] newRockOuterAu;
            float[] newRockInclinations;
            int[] newRockCounts;
            float[] newRockSizes;

            foreach (planet; planetWidgets) {
                if (planet.deleted) {
                    continue;
                }
                float aAu = 0.0f;
                bool validPlanet = false;
                try {
                    aAu = to!float(planet.axisEntry.getText());
                    validPlanet = aAu > 0.0f;
                } catch (Exception e) {
                    validPlanet = false;
                }
                if (!validPlanet) {
                    writeln("Planet ", planet.index, " not created because semimajor axis is 0 or invalid.");
                    continue;
                }

                newSemiMajorAxes ~= aAu * metersPerAu;

                float e = 0.0f;
                float inc = 0.0f;
                float trueAnom = 0.0f;
                float raan = 0.0f;
                float arg = 0.0f;
                float massEarth = 1.0f;
                try {
                    e = clampEccentricity(to!float(planet.eccEntry.getText()));
                } catch (Exception parseError) {
                    e = 0.0f;
                }
                try {
                    inc = to!float(planet.incEntry.getText()) * degToRad;
                } catch (Exception parseError) {
                    inc = 0.0f;
                }
                try {
                    trueAnom = to!float(planet.trueEntry.getText()) * degToRad;
                } catch (Exception parseError) {
                    trueAnom = 0.0f;
                }
                try {
                    raan = to!float(planet.raanEntry.getText()) * degToRad;
                } catch (Exception parseError) {
                    raan = 0.0f;
                }
                try {
                    arg = to!float(planet.argEntry.getText()) * degToRad;
                } catch (Exception parseError) {
                    arg = 0.0f;
                }
                try {
                    massEarth = to!float(planet.massEntry.getText());
                } catch (Exception parseError) {
                    massEarth = 1.0f;
                }
                if (massEarth <= 0.0f) {
                    massEarth = 1.0f;
                }

                newEccentricities ~= e;
                newInclinations ~= inc;
                newTrueAnomalies ~= trueAnom;
                newRaans ~= raan;
                newArgPeriapsis ~= arg;
                newMasses ~= massEarth * earthMassKg;

                // Texture selection
                string selectedTexture = planet.textureCombo.getActiveText();
                if (selectedTexture.length == 0) selectedTexture = "Mars";
                newPlanetTextures ~= selectedTexture;
            }

            settings.semiMajorAxes = newSemiMajorAxes;
            settings.eccentricities = newEccentricities;
            settings.inclinations = newInclinations;
            settings.trueAnomalies = newTrueAnomalies;
            settings.raans = newRaans;
            settings.argPeriapsis = newArgPeriapsis;
            settings.masses = newMasses;
            settings.planetTextures = newPlanetTextures;

            foreach (rock; rockWidgets) {
                if (rock.deleted) {
                    continue;
                }
                float innerAu = 0.0f;
                float outerAu = 0.0f;
                float incDeg = 0.0f;
                int count = 300;
                float size = 0.06f;
                try {
                    innerAu = to!float(rock.innerEntry.getText());
                } catch (Exception parseError) {
                    innerAu = 0.0f;
                }
                try {
                    outerAu = to!float(rock.outerEntry.getText());
                } catch (Exception parseError) {
                    outerAu = 0.0f;
                }
                try {
                    incDeg = to!float(rock.incEntry.getText());
                } catch (Exception parseError) {
                    incDeg = 0.0f;
                }
                try {
                    count = to!int(rock.countEntry.getText());
                } catch (Exception parseError) {
                    count = 300;
                }
                try {
                    size = to!float(rock.sizeEntry.getText());
                } catch (Exception parseError) {
                    size = 0.06f;
                }
                if (innerAu <= 0.0f || outerAu <= 0.0f) {
                    continue;
                }
                if (count < 1) {
                    count = 1;
                }
                if (size <= 0.0f) {
                    size = 0.06f;
                }
                if (outerAu < innerAu) {
                    float temp = innerAu;
                    innerAu = outerAu;
                    outerAu = temp;
                }
                newRockInnerAu ~= innerAu;
                newRockOuterAu ~= outerAu;
                newRockInclinations ~= incDeg;
                newRockCounts ~= count;
                newRockSizes ~= size;
            }

            settings.rockInnerAu = newRockInnerAu;
            settings.rockOuterAu = newRockOuterAu;
            settings.rockInclinationDeg = newRockInclinations;
            settings.rockCounts = newRockCounts;
            settings.rockSizes = newRockSizes;
        };


        auto addPlanetWidgets = (float aAu, float e, float iDeg, float fDeg, float raanDeg, float argDeg, float massEarth, string texture = "Mars") {
            PlanetWidgets planet;
            planet.index = cast(int)planetWidgets.length + 1;
            planet.header = new Label("Planet " ~ to!string(planet.index));
            planet.header.setXalign(0.0f);
            auto headerRow = row;
            grid.attach(planet.header, 0, row, 4, 1);
            row++;

            planet.axisLabel = new Label("a (AU)");
            grid.attach(planet.axisLabel, 0, row, 1, 1);
            planet.axisEntry = new Entry();
            planet.axisEntry.setWidthChars(8);
            planet.axisEntry.setText(to!string(aAu));
            grid.attach(planet.axisEntry, 1, row, 1, 1);
            planet.eccLabel = new Label("e");
            grid.attach(planet.eccLabel, 2, row, 1, 1);
            planet.eccEntry = new Entry();
            planet.eccEntry.setWidthChars(8);
            planet.eccEntry.setText(to!string(e));
            grid.attach(planet.eccEntry, 3, row, 1, 1);
            planet.incLabel = new Label("i (deg)");
            grid.attach(planet.incLabel, 4, row, 1, 1);
            planet.incEntry = new Entry();
            planet.incEntry.setWidthChars(8);
            planet.incEntry.setText(to!string(iDeg));
            grid.attach(planet.incEntry, 5, row, 1, 1);
            planet.trueLabel = new Label("f (deg)");
            grid.attach(planet.trueLabel, 6, row, 1, 1);
            planet.trueEntry = new Entry();
            planet.trueEntry.setWidthChars(8);
            planet.trueEntry.setText(to!string(fDeg));
            grid.attach(planet.trueEntry, 7, row, 1, 1);
            row++;

            planet.raanLabel = new Label("Ω (deg)");
            grid.attach(planet.raanLabel, 0, row, 1, 1);
            planet.raanEntry = new Entry();
            planet.raanEntry.setWidthChars(8);
            planet.raanEntry.setText(to!string(raanDeg));
            grid.attach(planet.raanEntry, 1, row, 1, 1);
            planet.argLabel = new Label("ω (deg)");
            grid.attach(planet.argLabel, 2, row, 1, 1);
            planet.argEntry = new Entry();
            planet.argEntry.setWidthChars(8);
            planet.argEntry.setText(to!string(argDeg));
            grid.attach(planet.argEntry, 3, row, 1, 1);
            planet.massLabel = new Label("m (Earth)");
            grid.attach(planet.massLabel, 4, row, 1, 1);
            planet.massEntry = new Entry();
            planet.massEntry.setWidthChars(8);
            planet.massEntry.setText(to!string(massEarth));
            grid.attach(planet.massEntry, 5, row, 1, 1);

            // Texture ComboBox with all 8 planet options
            planet.textureCombo = new ComboBoxText();
            string[] planetTextureNames = [
                "Mercury",
                "Venus",
                "Earth",
                "Mars",
                "Jupiter",
                "Saturn",
                "Uranus",
                "Neptune"
            ];
            foreach(name; planetTextureNames) {
                planet.textureCombo.appendText(name);
            }
            int defaultIdx = 3; // Mars
            foreach(idx, name; planetTextureNames) {
                   if (texture == name) {
                       defaultIdx = cast(int)idx;
                       break;
                   }
            }
            planet.textureCombo.setActive(defaultIdx);
            grid.attach(planet.textureCombo, 6, row, 2, 1);
            row++;

            planet.deleteBtn = new Button("Delete");
            planet.deleteBtn.setSizeRequest(80, -1);
            planet.deleteBtn.setHexpand(false);
            planet.deleteBtn.setVexpand(false);
            deleteButtonGroup.addWidget(planet.deleteBtn);
            grid.attach(planet.deleteBtn, 4, headerRow, 2, 1);

            planet.widgets = [planet.header, planet.axisLabel, planet.axisEntry, planet.eccLabel, planet.eccEntry,
                              planet.incLabel, planet.incEntry, planet.trueLabel, planet.trueEntry,
                              planet.raanLabel, planet.raanEntry, planet.argLabel, planet.argEntry,
                              planet.massLabel, planet.massEntry, planet.textureCombo, planet.deleteBtn];

            foreach (widget; planet.widgets) {
                widget.show();
                widget.setSensitive(true);
            }

            planetWidgets ~= planet;
            auto idx = cast(int)planetWidgets.length - 1;
            planetWidgets[idx].deleteBtn.addOnClicked(delegate void(Button b) {
                hidePlanetWidgets(planetWidgets[idx]);
                synchronized (settings) {
                    rebuildSettingsFromUI();
                    settings.restartRequested = true;
                    settings.paused = false;
                }
            });
        };

    addPlanetWidgets(1.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 1.0f, "Earth");
    addPlanetWidgets(1.524f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.107f, "Mars");

        auto addRockWidgets = (float innerAu, float outerAu, float incDeg, int count = 300, float size = 0.06f) {
            RockWidgets rock;
            rock.index = cast(int)rockWidgets.length + 1;
            rock.header = new Label("Rock field");
            rock.header.setXalign(0.0f);
            auto headerRow = row;
            grid.attach(rock.header, 0, row, 4, 1);
            row++;

            rock.innerLabel = new Label("Inner AU");
            grid.attach(rock.innerLabel, 0, row, 1, 1);
            rock.innerEntry = new Entry();
            rock.innerEntry.setWidthChars(8);
            rock.innerEntry.setText(to!string(innerAu));
            grid.attach(rock.innerEntry, 1, row, 1, 1);
            rock.outerLabel = new Label("Outer AU");
            grid.attach(rock.outerLabel, 2, row, 1, 1);
            rock.outerEntry = new Entry();
            rock.outerEntry.setWidthChars(8);
            rock.outerEntry.setText(to!string(outerAu));
            grid.attach(rock.outerEntry, 3, row, 1, 1);
            rock.incLabel = new Label("i (deg)");
            grid.attach(rock.incLabel, 4, row, 1, 1);
            rock.incEntry = new Entry();
            rock.incEntry.setWidthChars(8);
            rock.incEntry.setText(to!string(incDeg));
            grid.attach(rock.incEntry, 5, row, 1, 1);
            row++;

            rock.countLabel = new Label("Count");
            grid.attach(rock.countLabel, 0, row, 1, 1);
            rock.countEntry = new Entry();
            rock.countEntry.setWidthChars(8);
            rock.countEntry.setText(to!string(count));
            grid.attach(rock.countEntry, 1, row, 1, 1);
            rock.sizeLabel = new Label("Size");
            grid.attach(rock.sizeLabel, 2, row, 1, 1);
            rock.sizeEntry = new Entry();
            rock.sizeEntry.setWidthChars(8);
            rock.sizeEntry.setText(to!string(size));
            grid.attach(rock.sizeEntry, 3, row, 1, 1);
            row++;

            rock.deleteBtn = new Button("Delete");
            rock.deleteBtn.setSizeRequest(80, -1);
            rock.deleteBtn.setHexpand(false);
            rock.deleteBtn.setVexpand(false);
            deleteButtonGroup.addWidget(rock.deleteBtn);
            grid.attach(rock.deleteBtn, 4, headerRow, 2, 1);

            rock.widgets = [rock.header, rock.innerLabel, rock.innerEntry, rock.outerLabel, rock.outerEntry,
                            rock.incLabel, rock.incEntry, rock.countLabel, rock.countEntry,
                            rock.sizeLabel, rock.sizeEntry, rock.deleteBtn];
            foreach (widget; rock.widgets) {
                widget.show();
                widget.setSensitive(true);
            }

            rockWidgets ~= rock;
            auto idx = cast(int)rockWidgets.length - 1;
            rockWidgets[idx].deleteBtn.addOnClicked(delegate void(Button b) {
                foreach (widget; rockWidgets[idx].widgets) {
                    grid.remove(widget);
                    widget.hide();
                    widget.setSensitive(false);
                }
                rockWidgets[idx].deleted = true;
                synchronized (settings) {
                    rebuildSettingsFromUI();
                }
            });
        };

        auto applyBtn = new Button("Update & Restart");
        auto pauseBtn = new Button("Pause");
        auto addPlanetBtn = new Button("Add Planet");
        auto rockEnableBtn = new Button("Add Rocks");
        applyBtn.setHexpand(false);
        applyBtn.setVexpand(false);
        pauseBtn.setHexpand(false);
        pauseBtn.setVexpand(false);
        addPlanetBtn.setHexpand(false);
        addPlanetBtn.setVexpand(false);
        rockEnableBtn.setHexpand(false);
        rockEnableBtn.setVexpand(false);
        auto speedLabel = new Label("Speed (x)");
        auto speedEntry = new Entry();
        speedEntry.setWidthChars(6);
        speedEntry.setText("1.0");
        auto speedBtn = new Button("Set Speed");
        speedBtn.setHexpand(false);
        speedBtn.setVexpand(false);
        bool actionButtonsAttached = false;

        auto positionActionButtons = () {
            if (actionButtonsAttached) {
                grid.remove(applyBtn);
                grid.remove(pauseBtn);
                grid.remove(addPlanetBtn);
                grid.remove(rockEnableBtn);
                grid.remove(speedLabel);
                grid.remove(speedEntry);
                grid.remove(speedBtn);
            }
            grid.attach(applyBtn, 0, row, 2, 1);
            grid.attach(pauseBtn, 2, row, 2, 1);
            grid.attach(addPlanetBtn, 4, row, 2, 1);
            grid.attach(rockEnableBtn, 6, row, 2, 1);
            grid.attach(speedLabel, 0, row + 1, 1, 1);
            grid.attach(speedEntry, 1, row + 1, 1, 1);
            grid.attach(speedBtn, 2, row + 1, 2, 1);
            actionButtonsAttached = true;
            applyBtn.show();
            pauseBtn.show();
            addPlanetBtn.show();
            rockEnableBtn.show();
            speedLabel.show();
            speedEntry.show();
            speedBtn.show();
        };

        applyBtn.addOnClicked(delegate void(Button b) {
            synchronized (settings) {
                rebuildSettingsFromUI();
                settings.restartRequested = true;
                settings.paused = false;
            }
            pauseBtn.setLabel("Pause");
        });

        pauseBtn.addOnClicked(delegate void(Button b) {
            synchronized (settings) {
                settings.paused = !settings.paused;
                if (settings.paused) {
                    pauseBtn.setLabel("Resume");
                } else {
                    pauseBtn.setLabel("Pause");
                }
            }
        });

        addPlanetBtn.addOnClicked(delegate void(Button b) {
            addPlanetWidgets(1.0f, 0.0f, 0.0f, 0.0f, 0.0f, 0.0f, 1.0f);
            positionActionButtons();
        });

        rockEnableBtn.addOnClicked(delegate void(Button b) {
            addRockWidgets(2.0f, 3.5f, 0.0f);
            positionActionButtons();
        });

        speedBtn.addOnClicked(delegate void(Button b) {
            float speed = 1.0f;
            try {
                speed = to!float(speedEntry.getText());
            } catch (Exception parseError) {
                speed = 1.0f;
            }
            if (speed < 0.1f) {
                speed = 0.1f;
            }
            synchronized (settings) {
                settings.speedMultiplier = speed;
            }
            speedEntry.setText(to!string(speed));
        });

        win.addOnDestroy(delegate void(Widget w) {
            synchronized (settings) {
                settings.exitRequested = true;
            }
        });

        positionActionButtons();
        win.showAll();
    } catch (Exception e) {
        writeln("Error: ", e.msg);
    }

    return gtkAvailable;
}
